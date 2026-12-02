#!/usr/bin/env bash
# Read-only app HUD for the Waybar (called as: desktop hud [--debug]).
#
# Every mapped window across all workspaces, excluding hidden/scratchpad ones,
# grouped by app: one icon each with a raised count when an app has several
# windows. Browser windows that are really web apps (WhatsApp, YouTube, ...)
# get the web app's glyph. Emits Waybar custom-module JSON, and (by default)
# stays resident, rebuilding on Hyprland events. See apps/waybar/app-hud.conf.
set -uo pipefail
source "$(dirname "$(readlink -f "$0")")/lib.sh"

CONF="${APP_HUD_CONF:-$ROOT/apps/waybar/app-hud.conf}"
DEBUG=0
[[ "${1:-}" == "--debug" ]] && DEBUG=1

FALLBACK_APP='\uf2d0'   # generic window when no class rule matches
FALLBACK_WEB='\uf0ac'   # globe for an unrecognized web app

# Config rules, stored as parallel arrays.
KINDS=(); PATTERNS=(); GLYPHS=(); SCALES=()
PWA_NAMES=()

load_conf() {
  local line kind pat glyph scale
  [[ -f "$CONF" ]] || return 0
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ "$line" =~ ^[[:space:]]*($|#) ]] && continue
    read -r kind pat glyph scale <<<"$line"
    case "$kind" in
      browser|class|webapp) [[ -n "${glyph:-}" ]] || continue
                            KINDS+=("$kind"); PATTERNS+=("$pat")
                            GLYPHS+=("$glyph"); SCALES+=("${scale:-100}") ;;
      ignore)               KINDS+=("ignore"); PATTERNS+=("$pat")
                            GLYPHS+=(""); SCALES+=("100") ;;
    esac
  done <"$CONF"
}

# Chromium/Firefox PWA .desktop files name the web app; use those names so
# newly installed PWAs are recognized by title even without a webapp rule.
load_pwas() {
  local f name
  for f in "$HOME"/.local/share/applications/*.desktop \
           /usr/share/applications/*.desktop; do
    [[ -f "$f" ]] || continue
    grep -qiE '^(Exec=.*--app-id=|StartupWMClass=crx_)' "$f" || continue
    name="$(sed -n 's/^Name=//p' "$f" | head -n1)"
    [[ -n "$name" ]] && PWA_NAMES+=("$name")
  done
}

glyph_of() { printf '%b' "$1"; }

# sup N - render a number with Unicode superscript digits so the count sits at
# the icon's top-right without changing the line height (no rise, no shifting).
sup() {
  local n="$1" out="" d i
  local s0=$'\u2070' s1=$'\u00b9' s2=$'\u00b2' s3=$'\u00b3' s4=$'\u2074'
  local s5=$'\u2075' s6=$'\u2076' s7=$'\u2077' s8=$'\u2078' s9=$'\u2079'
  for ((i = 0; i < ${#n}; i++)); do
    case "${n:i:1}" in
      0) d=$s0 ;; 1) d=$s1 ;; 2) d=$s2 ;; 3) d=$s3 ;; 4) d=$s4 ;;
      5) d=$s5 ;; 6) d=$s6 ;; 7) d=$s7 ;; 8) d=$s8 ;; 9) d=$s9 ;;
    esac
    out+="$d"
  done
  printf '%s' "$out"
}

# render_glyph ESCSTR [PERCENT] - expand and, when PERCENT != 100, wrap in
# Pango markup so brand glyphs that render small (WhatsApp, Discord, ...) match.
render_glyph() {
  local g; g="$(glyph_of "$1")"
  local p="${2:-}"
  if [[ -n "$p" && "$p" != "100" ]]; then
    printf '<span size="%s%%">%s</span>' "$p" "$g"
  else
    printf '%s' "$g"
  fi
}

# matches PATTERNS STRING - '|'-separated case-insensitive globs
matches() {
  local s="${2,,}" p pc
  IFS='|' read -r -a _pats <<<"${1,,}"
  for p in "${_pats[@]}"; do
    pc="$p"; [[ -n "$pc" ]] || continue
    case "$s" in $pc) return 0 ;; esac
  done
  return 1
}

# matches_substr PATTERNS STRING - '|'-separated case-insensitive substrings
matches_substr() {
  local s="${2,,}" p
  IFS='|' read -r -a _pats <<<"${1,,}"
  for p in "${_pats[@]}"; do
    [[ -n "$p" ]] || continue
    [[ "$s" == *"$p"* ]] && return 0
  done
  return 1
}

# resolve CLASS_LOWER TITLE -> "key<TAB>glyph<TAB>display-name"
resolve() {
  local cls="$1" title="$2" i kind glyph="" is_browser=0 name lt
  for i in "${!KINDS[@]}"; do
    kind="${KINDS[$i]}"
    [[ "$kind" == browser || "$kind" == class ]] || continue
    matches "${PATTERNS[$i]}" "$cls" || continue
    glyph="$(render_glyph "${GLYPHS[$i]}" "${SCALES[$i]}")"
    [[ "$kind" == browser ]] && is_browser=1
    break
  done
  if (( is_browser )); then
    lt="${title,,}"
    for i in "${!KINDS[@]}"; do
      [[ "${KINDS[$i]}" == webapp ]] || continue
      matches_substr "${PATTERNS[$i]}" "$lt" || continue
      printf 'web:%s\t%s\t%s\n' "${PATTERNS[$i]}" "$(render_glyph "${GLYPHS[$i]}" "${SCALES[$i]}")" "${PATTERNS[$i]%%|*}"
      return
    done
    for name in "${PWA_NAMES[@]}"; do
      [[ -n "$name" ]] || continue
      [[ "$lt" == *"${name,,}"* ]] || continue
      printf 'web:%s\t%s\t%s\n' "${name,,}" "$(render_glyph "$FALLBACK_WEB" 100)" "$name"
      return
    done
  fi
  if [[ -n "$glyph" ]]; then
    printf 'class:%s\t%s\t%s\n' "$cls" "$glyph" "${cls:-window}"
  else
    printf 'class:%s\t%s\t%s\n' "${cls:-?}" "$(render_glyph "$FALLBACK_APP" 100)" "${cls:-window}"
  fi
}

xml_escape() {
  local s="$1"
  s="${s//&/&amp;}"; s="${s//</&lt;}"; s="${s//>/&gt;}"
  printf '%s' "$s"
}

emit() {
  local json cls icls title ws mapped hidden
  local key glyph disp
  local -A CNT=() GLYPH=() DISPLAY=() TITLES=()
  local -a ORDER=()

  json="$(hyprctl -j clients 2>/dev/null)" || json=''
  [[ -n "$json" ]] || json='[]'

  while IFS=$'\t' read -r cls icls title ws mapped hidden; do
    [[ "$mapped" == "true" ]] || continue
    [[ "$hidden" == "true" ]] && continue
    [[ "$ws" == special:* ]] && continue

    local src="${cls:-$icls}"; src="${src,,}"
    matches "$_IGNORE" "$src" && continue

    IFS=$'\t' read -r key glyph disp < <(resolve "$src" "$title")
    if [[ -z "${CNT[$key]:-}" ]]; then CNT[$key]=1; ORDER+=("$key")
    else CNT[$key]=$(( CNT[$key] + 1 )); fi
    GLYPH[$key]="$glyph"
    DISPLAY[$key]="$disp"
    TITLES[$key]+="${title}"$'\x1f'
  done < <(jq -r '.[] | [
      (.class // ""), (.initialClass // ""), (.title // ""),
      (.workspace.name // ""), ((.mapped // true) | tostring),
      ((.hidden // false) | tostring)
    ] | @tsv' <<<"$json" 2>/dev/null)

  local text="" tooltip=""
  local k n badge tl joined t
  while IFS= read -r k; do
    [[ -n "$k" ]] || continue
    glyph="${GLYPH[$k]}"; n="${CNT[$k]}"; disp="${DISPLAY[$k]}"
    badge=""
    (( n > 1 )) && badge="<span weight=\"bold\">$(sup "$n")</span>"
    text+="${glyph}${badge}  "
    IFS=$'\x1f' read -r -a _titles <<<"${TITLES[$k]}"
    joined=""
    for t in "${_titles[@]}"; do
      [[ -n "$t" ]] || continue
      [[ -n "$joined" ]] && joined+="  |  "
      joined+="$t"
    done
    tooltip+="$(xml_escape "$disp") (${n}):  $(xml_escape "$joined")"$'\n'
  done < <(printf '%s\n' "${ORDER[@]}" | sort)

  text="${text%  }"; tooltip="${tooltip%$'\n'}"

  if (( DEBUG )); then
    printf 'HUD debug: %d app(s)\n' "${#ORDER[@]}"
    printf '  %-10s %-6s %s\n' 'GLYPH' 'COUNT' 'APP'
    while IFS= read -r k; do
      [[ -n "$k" ]] || continue
      printf '  %-10s %-6s %s\n' "${GLYPH[$k]}" "${CNT[$k]}" "${DISPLAY[$k]}"
    done < <(printf '%s\n' "${ORDER[@]}" | sort)
    return 0
  fi

  if [[ -z "$text" ]]; then
    printf '%s\n' '{"text":"","tooltip":"No open windows","class":"apps"}'
  else
    jq -nc --arg text "$text" --arg tooltip "$tooltip" \
      '{ text: $text, tooltip: $tooltip, class: "apps" }'
  fi
}

# Computed once: the joined ignore patterns (kept in one string for matches()).
_IGNORE=""
build_ignore() {
  local i
  for i in "${!KINDS[@]}"; do
    [[ "${KINDS[$i]}" == ignore ]] && _IGNORE+="${PATTERNS[$i]}|"
  done
}
ignore_patterns() { printf '%s' "${_IGNORE%\|}"; }

socket_path() {  local base="${XDG_RUNTIME_DIR:-/run/user/$UID}/hypr" d
  if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" && -S "$base/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock" ]]; then
    printf '%s' "$base/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"; return 0
  fi
  for d in "$base"/*/; do
    [[ -S "${d}.socket2.sock" ]] && { printf '%s' "${d}.socket2.sock"; return 0; }
  done
  return 1
}

cleanup() { pkill -TERM -P "$$" 2>/dev/null; }

# Exit when the parent (Waybar) goes away, even on a hard kill, so resident
# instances never pile up across restarts.
watch_parent() {
  local parent="$1"
  while kill -0 "$parent" 2>/dev/null; do sleep 2; done
  kill -TERM "$$" 2>/dev/null
}

main() {
  load_conf
  build_ignore
  load_pwas
  emit
  (( DEBUG )) && return 0

  trap cleanup EXIT
  watch_parent "$PPID" &

  local sock ev
  if command -v socat >/dev/null 2>&1 && sock="$(socket_path)"; then
    while IFS= read -r ev; do
      case "${ev%%>>*}" in
        openwindow|closewindow|movewindow|movewindowv2|windowtitle|windowtitlev2|\
        togglegroup|moveintogroup|moveoutofgroup|pin|moveworkspace|moveworkspacev2|\
        fullscreen|changefloatingmode)
          while IFS= read -r -t 0.1 _; do :; done   # coalesce bursts
          emit ;;
      esac
    done < <(socat -U - "UNIX-CONNECT:${sock}" 2>/dev/null)
  else
    while true; do sleep 2; emit; done
  fi
}

main "$@"
