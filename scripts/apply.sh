#!/usr/bin/env bash
# Render a theme, relink, set its wallpaper, copy Firefox CSS, then reload running apps.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

THEME="${1:?usage: apply.sh <theme>}"
"$ROOT/scripts/render.sh" "$THEME"
"$ROOT/scripts/install.sh" >/dev/null

# GTK apps read their theme from dconf/gsettings, which takes precedence over
# gtk-3.0/settings.ini. Sync it so Thunar and friends actually follow the theme.
set_dconf() { # KEY VALUE
  local cur
  [[ -z "${2:-}" ]] && return 0
  cur="$(gsettings get org.gnome.desktop.interface "$1" 2>/dev/null | sed "s/^'//; s/'$//")"
  [[ "$cur" == "$2" ]] && return 0
  if gsettings set org.gnome.desktop.interface "$1" "$2" 2>/dev/null; then
    log "gtk $1: $2"
  fi
}
gtkini="$ROOT/generated/gtk-3.0/settings.ini"
if [[ -f "$gtkini" ]] && command -v gsettings >/dev/null 2>&1; then
  while IFS='=' read -r key val; do
    case "$key" in
      gtk-theme-name)        set_dconf gtk-theme    "$val" ;;
      gtk-icon-theme-name)   set_dconf icon-theme   "$val" ;;
      gtk-cursor-theme-name) set_dconf cursor-theme "$val" ;;
      gtk-font-name)         set_dconf font-name    "$val" ;;
    esac
  done < "$gtkini"
fi

css="$ROOT/generated/firefox/userChrome.css"
if [[ -f "$css" ]]; then
  for prof in "$HOME"/.var/app/org.mozilla.firefox/.mozilla/firefox/*.default* \
              "$HOME"/.mozilla/firefox/*.default*; do
    [[ -d "$prof" ]] || continue
    mkdir -p "$prof/chrome"
    cp "$css" "$prof/chrome/userChrome.css"
    log "firefox: $prof"
  done
fi

if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
  hyprctl reload >/dev/null && log "hyprland reloaded"
fi
if pgrep -x waybar >/dev/null 2>&1; then pkill -SIGUSR2 -x waybar; log "waybar reloaded"; fi
if command -v makoctl >/dev/null 2>&1; then makoctl reload >/dev/null 2>&1 || true; log "mako reloaded"; fi
if pgrep -x kitty >/dev/null 2>&1; then pkill -USR1 -x kitty; log "kitty reloaded"; fi
# Zed reloads the active theme when ~/.config/zed/themes changes. The theme is a
# symlink into the repo, so re-rendering its target emits no event in that
# directory. Re-create the link to produce one (MOVED_TO), so a running Zed
# picks up the new palette instead of keeping the one it loaded at startup.
zed_theme="$ROOT/generated/zed/themes/desktop.json"
if [[ -f "$zed_theme" ]]; then
  ln -sfn "$zed_theme" "$HOME/.config/zed/themes/desktop.json"
  if pgrep -x zed >/dev/null 2>&1 || pgrep -x zed-editor >/dev/null 2>&1; then
    log "zed theme refreshed"
  fi
fi

"$ROOT/scripts/wallpaper.sh" apply || log "no wallpapers yet for $THEME"

log "theme applied: $THEME"
