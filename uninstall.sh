#!/bin/sh
# SymPy Studio uninstaller - removes only SymPy Studio's own files
D=$(xdg-user-dir DESKTOP 2>/dev/null)
rm -rf "$HOME/.local/share/sympy-studio" "$HOME/.local/bin/sympy-studio" "$HOME/.local/share/icons/sympy-studio.svg" "$HOME/.local/share/applications/sympy-studio.desktop" "${D:-$HOME/Desktop}/SymPy Studio.desktop" "$HOME/Desktop/SymPy Studio.desktop"
echo "SymPy Studio removed."
