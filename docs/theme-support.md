# Theme support

| App | Support | How |
|---|---|---|
| Hyprland (borders, shadow) | full | `templates/hypr`, sourced by `hyprland.conf` |
| Waybar | full | `templates/waybar`, reloaded with SIGUSR2 |
| Mako | full | `templates/mako`, reloaded with `makoctl reload` |
| Rofi | full | `templates/rofi`, applied on next open |
| Kitty | full | `templates/kitty`, included by `kitty.conf`, reloaded with SIGUSR1 |
| Neovim | full | `templates/nvim`; `init.lua` loads `lua/theme.lua`, which themes the editor, syntax, treesitter and common plugins |
| Zed | full | `templates/zed` renders a Zed theme JSON from the palette; `apps/zed/settings.json` selects it. Regenerated per theme |
| Thunar (GTK) | full | GTK theme name, applied only if that theme is installed; `apply.sh` also syncs it to dconf, which GTK prefers over `settings.ini` |
| Firefox | partial | `userChrome.css`, copied into each profile; needs `toolkit.legacyUserProfileCustomizations.stylesheets` set to true |
| Hyprlock | not yet | colors are in its own config; can be templated later |
| lf, zsh, starship, mise | inherit | use kitty's ANSI colors |
| Hyprpaper | n/a | wallpaper only |
