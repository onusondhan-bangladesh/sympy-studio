# SymPy Studio

A desktop math workbench for Linux, built on SymPy and GTK 3. Made by **Onusondhan Software Company**.

## Install

Open a terminal, paste this one command and press Enter:

```bash
(curl -fsSL https://raw.githubusercontent.com/onusondhan-bangladesh/sympy-studio/main/install.sh || wget -qO- https://raw.githubusercontent.com/onusondhan-bangladesh/sympy-studio/main/install.sh) | bash
```

Type your password if asked (nothing shows while typing). Wait for `DONE`, then open **SymPy Studio** from the desktop icon or the applications menu.

Do not prefix the command with `sudo`. Supports apt, dnf, pacman, zypper and apk systems.

**Android (Termux):** first log in to a Debian proot (`proot-distro login debian`), then paste the command above inside it.

**No sudo (e.g. proot Debian on Android):** run `SS_ONLY_PKGS=1 bash install.sh` as root, then `SS_SKIP_PKGS=1 bash install.sh` as your user.

## Features

- Cell worksheet with coloured input (Shift+Enter)
- Click ∫ or ∂ and the cell shows a real integral sign or d/dx, with the answer typeset below it (click it to edit)
- Algebra, calculus, equations, ODEs, matrices, 2D and 3D plots
- Menus with dialogs, Greek letters, SVG icons, dark mode

```
solve([x^2=4], [x]);
integrate(x^2, x, 0, 1);
m: matrix([1,2],[3,4])$ determinant(m);
```

Not supported: `for`/`block` programming, `load()`, `desolve`.

## Uninstall

`bash uninstall.sh`

## Support

https://onusondhan-bangladesh.42web.io
