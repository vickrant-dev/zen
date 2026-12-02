# Waybar

The bar lives in `apps/waybar/config.jsonc` (layout) and
`templates/waybar/style.css.tmpl` (theme styling). The app HUD is a custom
module driven by `scripts/waybar-apps.sh`.

## App HUD

`scripts/waybar-apps.sh` (run as `desktop hud`) shows one icon per open app
across all workspaces:

- windows are grouped by app; an app with several windows gets a small raised
  count after its icon;
- hidden and scratchpad (`special:*`) windows are excluded;
- browser windows that are really web apps (WhatsApp, YouTube, Gmail, ...)
  show the web app's icon, detected from the window title.

It stays resident and rebuilds on Hyprland events (via the `.socket2.sock`
event stream), falling back to a 2 second poll if `socat` is unavailable.

### Icons

Icons live in `apps/waybar/app-hud.conf`, one rule per line:

```
<kind> <patterns> <glyph>
```

- `browser` - match the window class; shows the glyph and enables web-app
  detection by title.
- `class` - match the window class; shows the glyph.
- `webapp` - match the window title inside a browser; shows the glyph.
- `ignore` - match the window class; hides the window.

Patterns are `|`-separated, case-insensitive globs. Glyphs are Nerd Font /
Font Awesome glyphs written as `\uXXXX`. Prefer the *Mono* Nerd Font face for
single-width icons in the bar.

An optional trailing size (a percentage, e.g. `118`) enlarges a glyph; brand
icons such as WhatsApp or Discord render smaller than solid icons, so a small
boost evens them out.

Chromium and Firefox PWA `.desktop` files are read automatically, so a newly
installed web app is recognized by title even before you add a `webapp` rule.

Preview matches with:

```
desktop hud --debug
```

It prints each resolved app, its glyph and its window count.
