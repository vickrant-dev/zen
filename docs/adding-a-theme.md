# Adding a theme

1. `cp -r themes/catppuccin-mocha themes/<new>`
2. Edit `palette.env`: one hex value per token. Keep the same key names.
3. Edit `theme.env` for fonts and GTK/icon/cursor names.
4. `desktop theme <new>`

Every token used by a *shared* template must exist in every palette. Missing or misspelled tokens fail the render, so a broken theme never reaches a live config.

## Template overrides

Some schemes (for example sainnhe's gruvbox-material and everforest) assign colors to roles differently than the generic templates do. A theme can override any shared template by placing a file at the same relative path under its own directory:

```
themes/<name>/templates/<app>/<same path as templates/<app>/...>
```

`render.sh` prefers the theme copy when it exists, so the override applies only to that theme. This is how `gruvbox-material-hard` and `everforest-hard-dark` reproduce their author's exact kitty and Neovim mappings without changing other themes.

Overrides may reference extra tokens defined only in that theme's `palette.env` (for example `BG5`, `ORANGE`, `DIFF_ADD`). Those theme-specific tokens need not exist in other palettes, since no shared template uses them.
