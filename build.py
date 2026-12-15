#!/usr/bin/env python3
"""Rebuild install.sh from src/."""
import pathlib
root = pathlib.Path(__file__).parent
HEAD = r"""#!/usr/bin/env bash
# SymPy Studio installer - Onusondhan Software Company
set -e
main() {
[ -e /etc/os-release ] || { echo "Run inside Linux (on Android: inside proot Debian)."; exit 1; }
[ -z "$SUDO_USER" ] || [ -n "$SS_ONLY_PKGS" ] || { echo "Run without sudo; it asks for the password itself."; exit 1; }
SUDO=""
[ "$(id -u)" -eq 0 ] || SUDO=sudo
if [ -z "$SS_SKIP_PKGS" ]; then
  [ -z "$SUDO" ] || command -v sudo >/dev/null || { echo "No sudo. First run as root: SS_ONLY_PKGS=1 bash install.sh"; exit 1; }
  if command -v apt-get >/dev/null; then
    $SUDO apt-get update </dev/null || true
    $SUDO apt-get install -y python3 python3-gi python3-gi-cairo gir1.2-gtk-3.0 python3-sympy python3-numpy python3-matplotlib librsvg2-common fonts-dejavu-core adwaita-icon-theme xdg-utils </dev/null
  elif command -v dnf >/dev/null; then
    $SUDO dnf install -y python3 python3-gobject gtk3 python3-sympy python3-numpy python3-matplotlib librsvg2 dejavu-sans-fonts dejavu-sans-mono-fonts adwaita-icon-theme xdg-utils </dev/null
  elif command -v pacman >/dev/null; then
    $SUDO pacman -S --needed --noconfirm python python-gobject python-cairo gtk3 python-sympy python-numpy python-matplotlib librsvg ttf-dejavu adwaita-icon-theme xdg-utils </dev/null
  elif command -v zypper >/dev/null; then
    $SUDO zypper --non-interactive install python3 python3-gobject python3-gobject-Gdk python3-gobject-cairo typelib-1_0-Gtk-3_0 python3-sympy python3-numpy python3-matplotlib librsvg dejavu-fonts adwaita-icon-theme xdg-utils </dev/null
  elif command -v apk >/dev/null; then
    $SUDO apk add python3 py3-gobject3 py3-cairo gtk+3.0 py3-sympy py3-numpy py3-matplotlib librsvg ttf-dejavu adwaita-icon-theme xdg-utils </dev/null
  else
    echo "Unsupported distribution."; exit 1
  fi
fi
[ -z "$SS_ONLY_PKGS" ] || { echo "Packages installed. Now run as your user with SS_SKIP_PKGS=1."; return; }
PY=/usr/bin/python3; [ -x $PY ] || PY=$(command -v python3)
APP="$HOME/.local/share/sympy-studio"; BIN="$HOME/.local/bin/sympy-studio"
ICON="$HOME/.local/share/icons/sympy-studio.svg"; MENU="$HOME/.local/share/applications/sympy-studio.desktop"
mkdir -p "$APP" "$HOME/.local/bin" "$HOME/.local/share/icons" "$HOME/.local/share/applications"
rm -f "$APP"/*.py
"""
TAIL = r"""$PY -m py_compile "$APP"/*.py
printf '#!/bin/sh\nexport NO_AT_BRIDGE=1\n[ -n "$DISPLAY$WAYLAND_DISPLAY" ] || export DISPLAY=:0\nexec %s "%s/studio_app.py" "$@"\n' "$PY" "$APP" > "$BIN"
printf '[Desktop Entry]\nType=Application\nName=SymPy Studio\nExec="%s"\nIcon=%s\nCategories=Education;Science;Math;\nTerminal=false\n' "$BIN" "$ICON" > "$MENU"
chmod +x "$BIN" "$MENU"
DESK=$(xdg-user-dir DESKTOP 2>/dev/null || true)
[ -n "$DESK" ] && [ "$DESK" != "$HOME" ] || DESK="$HOME/Desktop"
mkdir -p "$DESK"; SHORT="$DESK/SymPy Studio.desktop"
cp "$MENU" "$SHORT"; chmod +x "$SHORT"
gio set "$SHORT" metadata::trusted true 2>/dev/null || true
gio set "$SHORT" metadata::xfce-exe-checksum "$(sha256sum "$SHORT" | cut -d' ' -f1)" 2>/dev/null || true
if $PY -c "import sympy,gi; gi.require_version('Gtk','3.0'); from gi.repository import Gtk"; then
  echo "DONE. Open SymPy Studio from the desktop icon."
else
  echo "Installed, but the GTK check failed (see the error above)."; return 1
fi
}
main "$@"
"""
body = ""
for f in sorted((root / "src").glob("*.py")) + [root / "src/icon.svg"]:
    dest = "$ICON" if f.suffix == ".svg" else "$APP/" + f.name
    body += 'cat > "%s" <<\'SS_EOF\'\n%s\nSS_EOF\n' % (dest, f.read_text().rstrip("\n"))
(root / "install.sh").write_text(HEAD + body + TAIL)
