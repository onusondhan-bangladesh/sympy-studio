#!/bin/sh
rm -rf "$HOME/.local/share/sympy-studio" "$HOME/.local/bin/sympy-studio" "$HOME/.local/share/icons/sympy-studio.svg" "$HOME/.local/share/applications/sympy-studio.desktop" "$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")/SymPy Studio.desktop"
echo "SymPy Studio removed."
