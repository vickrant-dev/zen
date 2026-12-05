#!/usr/bin/env bash
# Shared helpers. Sourced by the other scripts.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Hyprland's keybind environment doesn't include ~/.local/bin, where user tools
# (zed, etc.) live. Add it so `requires` checks and reloads find them too.
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) PATH="$HOME/.local/bin:$PATH" ;;
esac
export PATH
die() { echo "desktop: $*" >&2; exit 1; }
log() { echo "==> $*"; }
