#!/usr/bin/env bash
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
cat > "$APP/studio_app.py" <<'SS_EOF'
import atexit, re, shutil
import studio_syntax
import studio_wx as ui
from studio_wx import Gtk, old, eng, button, T, P

TABLE = """@Cell
Evaluate cell|!run
New cell|!new
Delete cell|!del
@Session
Interrupt|!stop
Restart session|kill(all);
@Equations
Solve…|solve([{Equation(s)=%}], [{Variable(s)=x}]);
Solve linear system…|linsolve([{Equations=x+y=3, x-y=1}], [{Variables=x,y}]);
Solve ODE…|ode2({Equation='diff(y,x)=y}, {Function=y}, {Variable=x});
@Algebra
Enter matrix…|matrix([{Row 1=1,2}], [{Row 2=3,4}]);
Determinant|determinant(%);
Invert matrix|invert(%);
Transpose|transpose(%);
Eigenvalues|eigenvalues(%);
Characteristic polynomial…|charpoly({Matrix=%}, {Variable=x});
@Calculus
Diff…|diff({Expression=%}, {Variable=x}, {Times=1});
Integrate…|integrate({Expression=%}, {Variable=x});
Definite integral…|integrate({Expression=%}, {Variable=x}, {From=0}, {To=1});
Limit…|limit({Expression=%}, {Variable=x}, {Point=0});
Series…|taylor({Expression=%}, {Variable=x}, {Point=0}, {Degree=5});
Sum…|sum({Term=k^2}, {Index=k}, {From=1}, {To=10});
Product…|product({Term=k}, {Index=k}, {From=1}, {To=5});
@Simplify
Simplify|ratsimp(%);
Simplify (r)|radcan(%);
Factor|factor(%);
Expand|expand(%);
Simplify (tr)|trigsimp(%);
Expand (tr)|trigexpand(%);
Reduce (tr)|trigreduce(%);
Rectform|rectform(%);
Subst…|subst({New=2}, {Old=x}, {Expression=%});
Partial fractions…|partfrac({Expression=%}, {Variable=x});
@List
Make list…|makelist({Term=k^2}, {Index=k}, {From=1}, {To=10});
Length|length(%);
@Plot
Plot 2D…|wxplot2d([{Expression(s)=sin(x)}], [x, {From=-5}, {To=5}]);
Plot 3D…|wxplot3d({Expression=x^2+y^2}, [x,-5,5], [y,-5,5]);
@Numeric
To float|float(%);"""

CMD = dict(l.split("|", 1) for l in TABLE.split("\n") if "|" in l)
old.MENUS = []

URL = "https://onusondhan-bangladesh.42web.io"

def support(win):
    d = Gtk.Dialog(title="Support", transient_for=win, modal=True)
    d.add_button("Close", Gtk.ResponseType.CLOSE)
    box = d.get_content_area()
    box.set_spacing(10)
    box.set_border_width(18)
    for text in ("Made by Onusondhan Software Company", "If you want to support us:"):
        box.add(Gtk.Label(label=text))
    box.add(Gtk.LinkButton.new_with_label(URL, URL))
    d.show_all()
    d.run()
    d.destroy()

class Studio(ui.Studio):
    def _build(self):
        ui.Studio._build(self)
        heart = P("M12 20s-8-5-8-11a4 4 0 0 1 8-2 4 4 0 0 1 8 2c0 6-8 11-8 11z", "#dc2626")
        row = Gtk.Box(spacing=8, margin=4)
        self.spin_dg.connect("value-changed", lambda w: setattr(self.engine, "digits", int(w.get_value())))
        for label, spin in (("Digits", self.spin_dg), ("Timeout (s)", self.spin_to)):
            row.pack_start(Gtk.Label(label=label), False, False, 0)
            row.pack_start(spin, False, False, 0)
        row.pack_end(button(heart, "Support", cb=lambda: support(self)), False, False, 0)
        self.status.get_parent().pack_start(row, False, False, 0)

    def _menubar(self):
        bar = old.Studio._menubar(self)
        for line in TABLE.split("\n"):
            if line[0] == "@":
                menu, top = Gtk.Menu(), Gtk.MenuItem(label=line[1:])
                top.set_submenu(menu)
                bar.append(top)
            else:
                item = Gtk.MenuItem(label=line.split("|")[0])
                item.connect("activate", lambda _w, n=line.split("|")[0]: self.command(n))
                menu.append(item)
        return bar

    def command(self, name):
        t = CMD[name]
        if t.startswith("!"):
            return {"!run": self.evaluate_input, "!new": lambda: self.new_cell().view.grab_focus(),
                    "!del": self.delete_cell, "!stop": self.stop_run}[t]()
        here = self.cur.text().strip().rstrip(";$") if not self.cur.results else ""
        fields = re.findall(r"\{([^=}]+)=([^}]*)\}", t)
        have_ans = self.engine.ns.get("ans") is not None   # "%" means the last result; with none, start from an example
        if fields:
            d = Gtk.Dialog(title=name, transient_for=self, modal=True)
            d.add_buttons("Cancel", Gtk.ResponseType.CANCEL, "OK", Gtk.ResponseType.OK)
            d.set_default_response(Gtk.ResponseType.OK)
            g, boxes = Gtk.Grid(row_spacing=6, column_spacing=10, margin=12), []
            for i, (label, value) in enumerate(fields):
                e = Gtk.Entry(text=(here or ("%" if have_ans else "x^2")) if value == "%" else value, width_chars=28, activates_default=True)
                g.attach(Gtk.Label(label=label, xalign=0), 0, i, 1, 1)
                g.attach(e, 1, i, 1, 1)
                boxes.append(e)
            d.get_content_area().add(g)
            d.show_all()
            ok = d.run() == Gtk.ResponseType.OK
            values = iter([e.get_text() for e in boxes])
            d.destroy()
            if not ok:
                return
            t = re.sub(r"\{[^}]*\}", lambda m: next(values), t)
        elif here:
            t = t.replace("%", here)
        self.run_code(t)

    def evaluate_input(self):
        t = self.cur.text().strip()
        if t:
            if not t.endswith((";", "$")):
                t += ";"
                self.cur.buf.set_text(t)
            self.run_code(t)

    def math_panel(self):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6, margin=8)
        def section(title, items, cols, open_=True):
            g = Gtk.Grid(column_spacing=4, row_spacing=4, column_homogeneous=True)
            for i, b in enumerate(items):
                g.attach(b, i % cols, i // cols, 1, 1)
            x = Gtk.Expander(label=title, expanded=open_)
            x.add(g)
            box.pack_start(x, False, False, 0)
        names = ("Simplify =|Simplify (r) √|Factor ()|Expand ab|Rectform a+i|Subst… ⇄|Simplify (tr) sin|Expand (tr) cos|"
                 "Reduce (tr) tan|Solve… x=|Solve ODE… y′|Diff… ∂|Integrate… ∫|Limit… lim|Series… Σ|Plot 2D… ∿|Plot 3D… 3D")
        items = []
        for entry in names.split("|"):
            n, icon = entry.rsplit(" ", 1)
            items.append(button(T(icon, "#2563eb"), n, cb=lambda n=n: self.command(n)))
        section("General Math", items, 2)
        def keys(chars):
            out = []
            for s in chars.split():
                b = Gtk.Button(label=s)
                b.get_style_context().add_class("ss-btn")
                b.connect("clicked", lambda _w, s=s: self.insert_snippet("√(" if s == "√" else s, False))
                out.append(b)
            return out
        section("Greek Letters", keys("α β γ δ ε ζ η θ ι κ λ μ ν ξ π ρ σ τ υ φ χ ψ ω Γ Δ Θ Λ Σ Φ Ψ Ω"), 6, False)
        section("Symbols", keys("π ∞ √ ^ ( ) [ ] = % : ;"), 6)
        sc = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER, propagate_natural_width=True)
        sc.add(box)
        return sc

if __name__ == "__main__":
    atexit.register(shutil.rmtree, eng.CACHE_DIR, True)
    win = Studio()
    win.connect("destroy", Gtk.main_quit)
    Gtk.main()
SS_EOF
cat > "$APP/studio_engine.py" <<'SS_EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""SymPy Studio engine: parsing, evaluation, plotting. No GUI code in here."""
import builtins
import importlib.util
import inspect
import keyword
import os
import re
import sys
import tempfile
import time
import types

import sympy as sp
from sympy.parsing.sympy_parser import (
    parse_expr, standard_transformations, convert_xor,
    implicit_multiplication, implicit_application, function_exponentiation)

TRANSFORMS = standard_transformations + (
    convert_xor, implicit_multiplication, implicit_application, function_exponentiation)
CACHE_DIR = tempfile.mkdtemp(prefix="sympy_studio_")

HELP_TEXT = """\
SYMPY STUDIO - QUICK GUIDE
==========================
Run              Shift+Enter or Ctrl+Enter      Stop a long job: Stop button / Ctrl+.
Many statements  separate with ;  or new lines  (end with $ to hide that output)
Comments         # text until end of line
Powers           x^2  or  x**2         Implicit product: 2x, 3 sin(x), (x+1)(x-1), 2pi
Equations        x^2 = 4  is an equation object;  solve(x^2 = 4, x)
Assign           a = 5         Function  f(x) := x^2 + 1   then   f(3)
Results          ans or _  = last result,   %o3 = output number 3
Constants        pi  E (or e)  I  oo  %pi %e %i      Unicode OK:  pi ∞ √ θ ω x² α β ...
Greek names      alpha beta gamma delta theta lam(=lambda) mu omega ...
                 ('lambda' is a Python keyword, so write lam)
Symbols          every letter a..z / A..Z is already a symbol; f is a function
                 ('N', 'S', 'Q' are plain symbols too; use numer(x, 30) for numeric values)

ALGEBRA    solve  solveset  linsolve  nsolve  roots  simplify  expand  factor  apart
           together  cancel  collect  trigsimp  expand_trig  expand_log  rewrite  subs
CALCULUS   diff(f, x, n)  integrate(f, x)  integrate(f, (x, a, b))  limit(f, x, x0)
           series(f, x, x0, n)  summation  product  laplace_transform  fourier_transform
           dsolve(f(x).diff(x, 2) + f(x) = 0, f(x))      seq(k^2, (k, 1, 10))
MATRIX     A = Matrix([[1, 2], [3, 4]])   A.det()  A.inv()  A.T  A.eigenvals()  A.eigenvects()
           A.rref()  A.rank()  A.nullspace()  A**3  eye(3)  zeros(2, 3)  diag(1, 2)
VECTORS    grad(f, [x, y, z])  divergence(F, [x, y, z])  curl(F)  laplacian(f)  jac(F, vars)
           dot(a, b)  cross(a, b)      hessian(f, [x, y])
NUMERIC    numer(pi, 50)   nsolve(cos(x) - x, x, 1)   factorint(360)   isprime(97)
           list(primerange(1, 50))   gcd  lcm  binomial  factorial  divisors  totient
PHYSICS    const.c  const.G  const.hbar  const.k_B  const.e ...   constants()
           units.convert_to(units.km/units.hour, units.m/units.second)
           euler_lagrange(L, q, t)
PLOTS      plot(sin(x), cos(x), (x, -2*pi, 2*pi))     plot(tan(x), (x, -5, 5), ylim=(-10, 10))
           plot3d(sin(x)*cos(y), (x, -3, 3), (y, -3, 3))
           parametric(cos(t), sin(2*t), (t, 0, 2*pi))     polar(1 + cos(theta), (theta, 0, 2*pi))
SESSION    reset()  kill(a)  kill(all)  variables()  help
Tab completes names.  Ctrl+Up / Ctrl+Down walks through input history.
"""

GREEK = {
    "α": "alpha", "β": "beta", "γ": "gamma", "δ": "delta", "ε": "epsilon", "ζ": "zeta",
    "η": "eta", "θ": "theta", "ι": "iota", "κ": "kappa", "λ": "lam", "μ": "mu", "ν": "nu",
    "ξ": "xi", "ρ": "rho", "σ": "sigma", "τ": "tau", "φ": "phi", "χ": "chi", "ψ": "psi",
    "ω": "omega", "Δ": "Delta", "Ω": "Omega", "Φ": "Phi", "Ψ": "Psi", "Θ": "Theta", "Σ": "Sigma",
}
GREEK_SYMBOLS = ("alpha beta gamma delta epsilon zeta eta theta iota kappa lam mu nu xi rho sigma "
                 "tau upsilon phi chi psi omega Delta Omega Phi Psi Theta Sigma").split()
SYMBOL_MAP = {"π": " pi ", "∞": " oo ", "√": " sqrt ", "×": "*", "·": "*", "÷": "/", "−": "-",
              "≤": "<=", "≥": ">=", "≠": "!="}
SUPERSCRIPT = dict(zip("⁰¹²³⁴⁵⁶⁷⁸⁹", "0123456789"))

PLOT_THEMES = {
    "light": dict(bg="#ffffff", ax="#f8fafc", fg="#1f2937", grid="#d6dce6",
                  cycle=["#2563eb", "#dc2626", "#059669", "#d97706", "#7c3aed", "#0891b2"]),
    "dark": dict(bg="#161925", ax="#1c2030", fg="#e5e7eb", grid="#343b57",
                 cycle=["#7aa2f7", "#f7768e", "#9ece6a", "#e0af68", "#bb9af7", "#7dcfff"]),
}

CONST = types.SimpleNamespace(
    c=sp.Integer(299792458), G=sp.Float("6.67430e-11"), h=sp.Float("6.62607015e-34"),
    hbar=sp.Float("1.054571817e-34"), k_B=sp.Float("1.380649e-23"), e=sp.Float("1.602176634e-19"),
    N_A=sp.Float("6.02214076e23"), R=sp.Float("8.314462618"), eps0=sp.Float("8.8541878128e-12"),
    mu0=sp.Float("1.25663706212e-6"), k_e=sp.Float("8.9875517923e9"), m_e=sp.Float("9.1093837015e-31"),
    m_p=sp.Float("1.67262192369e-27"), m_n=sp.Float("1.67492749804e-27"), g=sp.Float("9.80665"),
    sigma=sp.Float("5.670374419e-8"), atm=sp.Integer(101325), amu=sp.Float("1.66053906660e-27"))

_X, _Y, _Z = sp.symbols("x y z")
BUILTIN_NAMES = ("abs all any bool complex dict divmod enumerate filter float int isinstance len list map "
                 "max min pow range reversed round set sorted str sum tuple zip").split()


class _LazyUnits(object):
    def __getattr__(self, name):
        import sympy.physics.units as U
        return getattr(U, name)


def _attr_dummy(*a, **k):
    return None


# ---------------------------------------------------------------- text preprocessing
def preprocess(s):
    s = re.sub(r"%o(\d+)", r"OUT[\1]", s)
    s = re.sub(r"%(pi|e|i)(?![A-Za-z0-9_])", lambda m: {"pi": "pi", "e": "E", "i": "I"}[m.group(1)], s)
    s = re.sub("([⁰¹²³⁴⁵⁶⁷⁸⁹]+)", lambda m: "**" + "".join(SUPERSCRIPT[c] for c in m.group(1)), s)
    for k, v in SYMBOL_MAP.items():
        s = s.replace(k, v)
    for k, v in GREEK.items():
        s = s.replace(k, " %s " % v)
    # 2x -> 2*x, 3pi -> 3*pi (but keep 1e5 / 2e-3 as numbers)
    s = re.sub(r"(?<![\w.])(\d+(?:\.\d+)?)(?![eE][+-]?\d)(?=[A-Za-z_])", r"\1*", s)
    return s


def split_statements(text):
    """Split on ; $ and newlines that are outside brackets/strings. Returns [(stmt, suppress)]."""
    out, buf, depth, quote, comment = [], [], 0, None, False
    for ch in text + "\n":
        if comment:
            if ch == "\n":
                comment = False
            else:
                continue
        if quote:
            buf.append(ch)
            if ch == quote:
                quote = None
            continue
        if ch in "'\"":
            quote = ch
            buf.append(ch)
            continue
        if ch == "#":
            comment = True
            continue
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth = max(0, depth - 1)
        if depth == 0 and ch in ";$\n":
            stmt = "".join(buf).strip()
            if stmt:
                out.append((stmt, ch == "$"))
            buf = []
        else:
            buf.append(ch)
    tail = "".join(buf).strip()
    if tail:
        out.append((tail, False))
    return out


def _lone_equals(code):
    """[(index, depth)] of every '=' that is not part of == <= >= != :=."""
    depth, quote, res = 0, None, []
    n = len(code)
    for i, ch in enumerate(code):
        if quote:
            if ch == quote:
                quote = None
            continue
        if ch in "'\"":
            quote = ch
        elif ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
        elif ch == "=":
            prev = code[i - 1] if i > 0 else ""
            nxt = code[i + 1] if i + 1 < n else ""
            if nxt == "=" or prev in "=<>!:":
                continue
            res.append((i, depth))
    return res


def convert_equations(code, is_symbol=None):
    """Turn  lhs = rhs  (outside keyword arguments) into Eq(lhs, rhs)."""
    reps = []
    for i, depth in _lone_equals(code):
        j, d = i - 1, 0
        while j >= 0:
            ch = code[j]
            if ch in ")]}":
                d += 1
            elif ch in "([{":
                if d == 0:
                    break
                d -= 1
            elif ch == "," and d == 0:
                break
            j -= 1
        s = j + 1
        opener, j2, d2 = "", i - 1, 0
        while j2 >= 0:   # the bracket that really encloses this '='
            ch = code[j2]
            if ch in ")]}":
                d2 += 1
            elif ch in "([{":
                if d2 == 0:
                    opener = ch
                    break
                d2 -= 1
            j2 -= 1
        k, d = i + 1, 0
        while k < len(code):
            ch = code[k]
            if ch in "([{":
                d += 1
            elif ch in ")]}":
                if d == 0:
                    break
                d -= 1
            elif ch == "," and d == 0:
                break
            k += 1
        lhs, rhs = code[s:i], code[i + 1:k]
        kw = re.fullmatch(r"\s*([A-Za-z_]\w*)\s*", lhs)
        if opener == "(" and kw and not (is_symbol and is_symbol(kw.group(1))):
            continue  # keyword argument such as ics=...
        reps.append((s, k, lhs.strip(), rhs.strip()))
    for s, k, lhs, rhs in sorted(reps, reverse=True):
        code = code[:s] + "Eq(%s, %s)" % (lhs, rhs) + code[k:]
    return code


FUNCDEF = re.compile(r"^\s*([A-Za-z_]\w*)\s*\(([^()]*)\)\s*:=\s*(.+?)\s*$", re.S)
ASSIGN_LHS = re.compile(r"^\s*[A-Za-z_]\w*(\s*,\s*[A-Za-z_]\w*)*\s*$")
FUNC_OF_SYMBOLS = re.compile(r"(?<![\w.])([A-Za-z]\w*)\s*\(\s*([A-Za-z]\w*(?:\s*,\s*[A-Za-z]\w*)*)\s*\)")
COLON_ASSIGN = re.compile(r"^\s*([A-Za-z_]\w*)\s*:=(?!=)\s*(.+?)\s*$", re.S)


class Result(object):
    def __init__(self, n=0, stmt="", suppress=False):
        self.n, self.stmt, self.suppress = n, stmt, suppress
        self.kind = ""          # value assign funcdef text plot none error
        self.text = ""
        self.latex = ""
        self.approx = ""
        self.img = {"light": None, "dark": None}
        self.in_img = None      # typeset picture of the input, e.g. the integral sign for integrate(...)
        self.plot = None
        self.printed = []
        self.elapsed = 0.0


class PlotImage(object):
    def __init__(self, path):
        self.path = path

    def __repr__(self):
        return "<plot>"


# ---------------------------------------------------------------- vector helpers
def grad(f, vs=(_X, _Y, _Z)):
    return sp.Matrix([sp.diff(f, v) for v in vs])


def divergence(F, vs=(_X, _Y, _Z)):
    return sum(sp.diff(F[i], v) for i, v in enumerate(vs))


def curl(F, vs=(_X, _Y, _Z)):
    x, y, z = vs
    return sp.Matrix([sp.diff(F[2], y) - sp.diff(F[1], z),
                      sp.diff(F[0], z) - sp.diff(F[2], x),
                      sp.diff(F[1], x) - sp.diff(F[0], y)])


def laplacian(f, vs=(_X, _Y, _Z)):
    return sum(sp.diff(f, v, 2) for v in vs)


def jac(F, vs):
    return sp.Matrix(F).jacobian(list(vs))


def cross(a, b):
    return sp.Matrix(a).cross(sp.Matrix(b))


def dot(a, b):
    return sp.Matrix(a).dot(sp.Matrix(b))


def euler_lagrange(L, q, t):
    qd = sp.diff(q, t)
    return sp.Eq(sp.simplify(sp.diff(sp.diff(L, qd), t) - sp.diff(L, q)), 0)


# ---------------------------------------------------------------- the engine
class Engine(object):
    def __init__(self):
        self.digits = 15
        self.counter = 0
        self.theme = "light"
        self._plot_k = 0
        self._printed = []
        self.mpl_ok = bool(importlib.util.find_spec("matplotlib") and importlib.util.find_spec("numpy"))
        self.reset()

    # -- namespace ---------------------------------------------------
    def reset(self):
        ns = {k: v for k, v in vars(sp).items() if not k.startswith("_")}
        for ch in "abcdefghijklmnopqrstuvwxyzABCDFGHJKLMNOPQRSTUVWXYZ":
            ns[ch] = sp.Symbol(ch)
        for nm in BUILTIN_NAMES:
            ns[nm] = getattr(builtins, nm)
        ns.update(e=sp.E, E=sp.E, I=sp.I, f=sp.Function("f"), ln=sp.log, conj=sp.conjugate,
                  Gamma=sp.gamma, Beta=sp.beta)
        for nm in GREEK_SYMBOLS:
            ns[nm] = sp.Symbol(nm)
        ns.update(
            plot=self._plot, plot3d=self._plot3d, parametric=self._parametric, polar=self._polar,
            numer=self._numer, seq=self._seq, grad=grad, divergence=divergence, curl=curl,
            laplacian=laplacian, jac=jac, cross=cross, dot=dot, euler_lagrange=euler_lagrange,
            const=CONST, units=_LazyUnits(), constants=lambda: dict(vars(CONST)),
            reset=self._cmd_reset, kill=self._kill, variables=self._variables,
            set_digits=self._set_digits)
        ns["print"] = self._print
        self.outputs = {}
        ns["OUT"] = self.outputs
        ns["ans"] = ns["_"] = None
        self.ns = ns
        self._base = dict(ns)
        self.user_vars = {}

    def names(self):
        return [k for k in self.ns if not k.startswith("_") and len(k) > 1]

    def next_label(self):
        self.counter += 1
        return self.counter

    # -- session commands -------------------------------------------
    def _print(self, *args, **kw):
        self._printed.append(" ".join(str(a) for a in args))

    def _cmd_reset(self):
        self.reset()
        return "Session reset: all variables and definitions were cleared."

    def _kill(self, name):
        if name is all or name == "all":
            for nm in list(self.user_vars):
                self._restore(nm)
            return "All user variables removed."
        nm = str(name)
        if nm not in self.user_vars:
            return "'%s' is not a user variable." % nm
        self._restore(nm)
        return "'%s' removed." % nm

    def _restore(self, nm):
        self.user_vars.pop(nm, None)
        if nm in self._base:
            self.ns[nm] = self._base[nm]
        else:
            self.ns.pop(nm, None)

    def _variables(self):
        return dict(self.user_vars)

    def _set_digits(self, n):
        self.digits = max(5, int(n))
        return "Numeric precision: %d digits" % self.digits

    def _numer(self, expr, digits=None):
        d = int(digits or self.digits)
        if isinstance(expr, (list, tuple)):
            return [self._numer(v, d) for v in expr]
        return sp.sympify(expr).evalf(d)

    def _seq(self, expr, rng):
        var, a, b = rng
        expr = sp.sympify(expr)
        return [expr.subs(var, k) for k in range(int(a), int(b) + 1)]

    # -- evaluation --------------------------------------------------
    def _eval(self, code):
        code = convert_equations(code.strip(), lambda n: isinstance(self.ns.get(n), sp.Symbol))
        if not code:
            raise ValueError("empty expression")
        code = FUNC_OF_SYMBOLS.sub(self._as_function, code)
        for m in re.finditer(r"(?<![\w.])([A-Za-z_]\w*)\s*\(", code):
            nm = m.group(1)
            if nm not in self.ns and not keyword.iskeyword(nm):
                self.ns[nm] = sp.Function(nm)
        saved = {}
        for m in re.finditer(r"\.\s*([A-Za-z_]\w*)\s*\(", code):  # method calls such as .subs( .n(
            nm = m.group(1)
            if nm not in saved:
                saved[nm] = self.ns.get(nm, _attr_dummy if nm not in self.ns else None)
                if nm in self.ns:
                    saved[nm] = self.ns[nm]
                self.ns[nm] = _attr_dummy
        try:
            return parse_expr(code, local_dict=self.ns, global_dict=self.ns, transformations=TRANSFORMS)
        finally:
            for nm, old in saved.items():
                if nm in self._base or old is not _attr_dummy:
                    self.ns[nm] = old
                else:
                    self.ns.pop(nm, None)

    def _as_function(self, m):
        """y(x), x(t), theta(t): a plain symbol applied to bare names is an undefined function."""
        nm = m.group(1)
        if nm in self.user_vars or not isinstance(self.ns.get(nm), sp.Symbol):
            return m.group(0)
        key = "_fn_" + nm
        if key not in self.ns:
            self.ns[key] = sp.Function(nm)
        return "%s(%s)" % (key, m.group(2))

    @staticmethod
    def _check_name(nm):
        if keyword.iskeyword(nm):
            raise ValueError("'%s' is a Python keyword. Use another name (for lambda write lam)." % nm)
        if nm.startswith("__"):
            raise ValueError("invalid name '%s'" % nm)

    def evaluate(self, stmt, n, render=False):
        res = Result(n, stmt)
        self._printed = []
        t0 = time.time()
        try:
            value = self._run(stmt, res)
            if not res.kind:
                self._fill(value, res)
            if render and res.kind in ("value", "assign", "funcdef") and res.latex:
                self._render(res)
            if res.kind in ("value", "assign"):
                self._typeset_input(res)
        except KeyboardInterrupt:
            res.kind, res.text = "error", "Interrupted."
        except RecursionError:
            res.kind, res.text = "error", "Recursion limit reached."
        except Exception as exc:
            res.kind, res.text = "error", self._explain(exc)
        res.printed = list(self._printed)
        res.elapsed = time.time() - t0
        return res

    @staticmethod
    def _explain(exc):
        name = type(exc).__name__
        msg = str(exc).strip() or name
        if name in ("SyntaxError", "TokenError"):
            return "Syntax error - check brackets, operators and commas.  (%s)" % msg
        if name == "KeyError":
            return "No such item: %s  (check the output number)" % msg
        return "%s: %s" % (name, msg)

    def _run(self, stmt, res):
        code = preprocess(stmt).strip()
        if code.lower() in ("help", "?", "commands"):
            res.kind, res.text = "text", HELP_TEXT
            return None
        mk = re.match(r"^\s*kill\s*\(\s*([A-Za-z_]\w*)\s*\)\s*$", code)
        if mk:
            res.kind, res.text = "text", self._kill(mk.group(1))
            return None
        ca = COLON_ASSIGN.match(code)
        if ca:
            code = "%s = %s" % (ca.group(1), ca.group(2))
        m = FUNCDEF.match(code)
        if m:
            name = m.group(1)
            args = [a.strip() for a in m.group(2).split(",") if a.strip()]
            self._check_name(name)
            syms = [sp.Symbol(a) for a in args]
            old = {a: self.ns[a] for a in args if a in self.ns}
            for a, s in zip(args, syms):
                self.ns[a] = s
            try:
                expr = self._eval(m.group(3))
            finally:
                for a in args:
                    if a in old:
                        self.ns[a] = old[a]
                    else:
                        self.ns.pop(a, None)
            fn = sp.Lambda(tuple(syms), expr)
            self.ns[name] = fn
            self.user_vars[name] = fn
            head = "%s(%s) := " % (name, ", ".join(args))
            self.outputs[res.n] = fn
            res.kind = "funcdef"
            res.text = head + self._oneline(expr)
            res.latex = head + sp.latex(expr)
            return None
        lones = [i for i, d in _lone_equals(code) if d == 0]
        if lones and ASSIGN_LHS.match(code[:lones[0]]):
            names = [s.strip() for s in code[:lones[0]].split(",") if s.strip()]
            for nm in names:
                self._check_name(nm)
            value = self._eval(code[lones[0] + 1:])
            vals = [value] if len(names) == 1 else list(value)
            if len(vals) != len(names):
                raise ValueError("expected %d values but got %d" % (len(names), len(vals)))
            texts, lats = [], []
            for nm, v in zip(names, vals):
                self.ns[nm] = v
                self.user_vars[nm] = v
                p = self._pretty(v)
                texts.append(nm + (" =\n" if "\n" in p else " = ") + p)
                lats.append(nm + " = " + self._latex(v))
            self.ns["ans"] = self.ns["_"] = vals[-1]
            self.outputs[res.n] = vals[-1]
            res.kind = "assign"
            res.text = "\n".join(texts)
            res.latex = r",\ \ ".join(lats) if all(lats) else ""
            res.approx = self._approx(vals[-1]) if len(vals) == 1 else ""
            return None
        return self._eval(code)

    def _fill(self, value, res):
        if inspect.isgenerator(value) or isinstance(value, (range, map, filter, zip)):
            value = list(value)
        if value is None:
            res.kind = "none"
            return
        self.outputs[res.n] = value
        self.ns["ans"] = self.ns["_"] = value
        if isinstance(value, PlotImage):
            res.kind, res.plot = "plot", value.path
            return
        res.kind = "value"
        res.text = self._pretty(value)
        res.latex = self._latex(value)
        res.approx = self._approx(value)

    # -- formatting --------------------------------------------------
    @staticmethod
    def _pretty(v):
        if isinstance(v, str):
            return v
        try:
            return sp.pretty(v, use_unicode=True, wrap_line=False)
        except Exception:
            return str(v)

    def _oneline(self, v):
        p = self._pretty(v)
        return p if "\n" not in p else sp.sstr(v).replace("**", "^")

    @staticmethod
    def _latex(v):
        if v is None or isinstance(v, str):
            return ""
        if isinstance(v, bool):
            return r"\mathrm{%s}" % v
        try:
            return sp.latex(v)
        except Exception:
            return ""

    def _approx(self, v):
        try:
            if not (isinstance(v, sp.Expr) and v.is_number):
                return ""
            if v.is_Integer or v.is_Float or v in (sp.oo, -sp.oo, sp.zoo, sp.nan):
                return ""
            return "≈ " + str(v.evalf(self.digits))
        except Exception:
            return ""

    def _render(self, res):
        """Render the LaTeX of a result to PNGs (light and dark ink) using matplotlib mathtext."""
        if not self.mpl_ok or len(res.latex) > 900:
            return
        try:
            import matplotlib
            from matplotlib.figure import Figure
            matplotlib.rcParams["mathtext.fontset"] = "cm"
        except Exception:
            return
        for key, color in (("light", "#111827"), ("dark", "#e6edf3")):
            path = os.path.join(CACHE_DIR, "m%d_%s.png" % (res.n, key))
            try:
                fig = Figure(figsize=(1, 1), dpi=100)
                fig.text(0, 0, "$%s$" % res.latex, fontsize=15, color=color)
                fig.savefig(path, dpi=100, bbox_inches="tight", pad_inches=0.05, transparent=True)
                res.img[key] = path
            except Exception:
                res.img = {"light": None, "dark": None}
                return

    # -- typeset input: integrate(...) shown as an integral sign, diff(...) as d/dx ----------
    @staticmethod
    def _split_args(text):
        out, buf, depth = [], [], 0
        for ch in text:
            if ch in "([{":
                depth += 1
            elif ch in ")]}":
                depth -= 1
                if depth < 0:       # e.g. integrate(a, x) + integrate(b, x): not a single call
                    return [""]
            if ch == "," and depth == 0:
                out.append("".join(buf))
                buf = []
            else:
                buf.append(ch)
        out.append("".join(buf))
        return [a.strip() for a in out]

    def _input_latex(self, stmt):
        """LaTeX of the *question* for integrate(f, x) / integrate(f, x, a, b) / diff(f, x[, n]), else ''."""
        m = re.match(r"^(integrate|diff)\s*\((.*)\)$", preprocess(stmt).strip(), re.S)
        if not m:
            return ""
        args = self._split_args(m.group(2))
        if any(not a for a in args):
            return ""
        vals = [self._eval(a) for a in args]
        if m.group(1) == "integrate":
            if len(vals) == 2:
                obj = sp.Integral(vals[0], vals[1])
            elif len(vals) == 4:
                obj = sp.Integral(vals[0], (vals[1], vals[2], vals[3]))
            else:
                return ""
        else:
            if len(vals) == 2:
                obj = sp.Derivative(vals[0], vals[1])
            elif len(vals) == 3 and vals[2].is_Integer and vals[2] > 0:
                obj = sp.Derivative(vals[0], (vals[1], vals[2]))
            else:
                return ""
        return sp.latex(obj)

    def _typeset_input(self, res):
        """Render the input of integrate()/diff() as a picture (light and dark ink). Never raises."""
        if not self.mpl_ok:
            return
        try:
            tex = self._input_latex(res.stmt)
            if not tex or len(tex) > 900:
                return
            import matplotlib
            from matplotlib.figure import Figure
            matplotlib.rcParams["mathtext.fontset"] = "cm"
            img = {}
            for key, color in (("light", "#111827"), ("dark", "#e6edf3")):
                path = os.path.join(CACHE_DIR, "i%d_%s.png" % (res.n, key))
                fig = Figure(figsize=(1, 1), dpi=100)
                fig.text(0, 0, "$%s$" % tex, fontsize=17, color=color)
                fig.savefig(path, dpi=100, bbox_inches="tight", pad_inches=0.05, transparent=True)
                img[key] = path
            res.in_img = img
        except Exception:
            res.in_img = None
            if os.environ.get("SS_DEBUG"):      # run  SS_DEBUG=1 sympy-studio  to see why no integral sign appeared
                import traceback
                traceback.print_exc()

    def preload_mpl(self):
        try:
            import numpy  # noqa: F401
            from matplotlib.figure import Figure
            from matplotlib.backends.backend_agg import FigureCanvasAgg
            fig = Figure(figsize=(1, 1))
            fig.text(0, 0, "$x^2$")
            FigureCanvasAgg(fig).draw()
        except Exception:
            pass

    # -- plotting ----------------------------------------------------
    def _mpl(self):
        try:
            import numpy as np
            from matplotlib.figure import Figure
        except ImportError:
            raise RuntimeError("Plotting needs matplotlib.  Termux: pkg install python-numpy matplotlib   |   "
                               "Debian/Ubuntu: sudo apt install python3-matplotlib")
        return np, Figure

    @staticmethod
    def _range(r):
        var, lo, hi = r
        return var, float(sp.N(lo)), float(sp.N(hi))

    def _style(self, fig, ax, three_d=False):
        th = PLOT_THEMES.get(self.theme, PLOT_THEMES["light"])
        fig.patch.set_facecolor(th["bg"])
        ax.set_facecolor(th["ax"])
        try:
            ax.tick_params(colors=th["fg"])
            ax.xaxis.label.set_color(th["fg"])
            ax.yaxis.label.set_color(th["fg"])
            ax.title.set_color(th["fg"])
            if not three_d:
                for s in ax.spines.values():
                    s.set_color(th["grid"])
                ax.grid(True, color=th["grid"], alpha=0.7, linewidth=0.7)
        except Exception:
            pass
        return th

    def _save(self, fig):
        self._plot_k += 1
        path = os.path.join(CACHE_DIR, "plot%d.png" % self._plot_k)
        fig.savefig(path, dpi=100, facecolor=fig.get_facecolor())
        return PlotImage(path)

    def _plot(self, *args, **kw):
        np, Figure = self._mpl()
        exprs, rng = [], None
        for a in args:
            if isinstance(a, tuple) and len(a) == 3 and isinstance(a[0], sp.Symbol):
                rng = a
            elif isinstance(a, (list, tuple)):
                exprs += list(a)
            else:
                exprs.append(a)
        if not exprs:
            raise ValueError("usage: plot(expr1, expr2, (x, a, b))")
        exprs = [sp.sympify(e) for e in exprs]
        if rng:
            var, lo, hi = self._range(rng)
        else:
            fs = sorted(set().union(*[e.free_symbols for e in exprs]), key=lambda s: s.name)
            var, lo, hi = (fs[0] if fs else sp.Symbol("x")), -10.0, 10.0
        xs = np.linspace(lo, hi, int(kw.get("points", 900)))
        series = []
        for e in exprs:
            fn = sp.lambdify(var, e, modules="numpy")
            with np.errstate(all="ignore"):
                ys = np.broadcast_to(np.asarray(fn(xs), dtype=complex), xs.shape).copy()
            ys = np.where(np.abs(ys.imag) < 1e-9, ys.real, np.nan)
            ys[np.abs(ys) > 1e9] = np.nan
            series.append(ys)
        fig = Figure(figsize=(6.6, 4.1), dpi=100)
        ax = fig.add_subplot(111)
        th = self._style(fig, ax)
        vals = np.concatenate([s[np.isfinite(s)] for s in series])
        ylim, clip, span = kw.get("ylim"), False, 1.0
        if ylim is None and vals.size > 10:
            p1, p99 = np.percentile(vals, [2, 98])
            span = max(float(p99 - p1), 1e-9)
            if float(vals.max() - vals.min()) > 6 * span:
                clip = True
                ax.set_ylim(p1 - 0.6 * span, p99 + 0.6 * span)
        for k, (e, ys) in enumerate(zip(exprs, series)):
            if clip:
                jump = np.where(np.abs(np.diff(ys)) > 2.5 * span)[0]
                ys[jump] = np.nan
            ax.plot(xs, ys, color=th["cycle"][k % 6], linewidth=2.0, label=sp.sstr(e).replace("**", "^"))
        if ylim is not None:
            ax.set_ylim(float(ylim[0]), float(ylim[1]))
        ax.axhline(0, color=th["fg"], linewidth=0.8, alpha=0.45)
        ax.axvline(0, color=th["fg"], linewidth=0.8, alpha=0.45)
        ax.set_xlabel(str(var))
        if kw.get("title"):
            ax.set_title(str(kw["title"]))
        if len(exprs) > 1:
            leg = ax.legend(facecolor=th["ax"], edgecolor=th["grid"])
            for t in leg.get_texts():
                t.set_color(th["fg"])
        fig.tight_layout()
        return self._save(fig)

    def _plot3d(self, expr, xr, yr, **kw):
        np, Figure = self._mpl()
        from mpl_toolkits.mplot3d import Axes3D  # noqa: F401
        xv, xl, xh = self._range(xr)
        yv, yl, yh = self._range(yr)
        X, Y = np.meshgrid(np.linspace(xl, xh, 70), np.linspace(yl, yh, 70))
        fn = sp.lambdify((xv, yv), sp.sympify(expr), modules="numpy")
        with np.errstate(all="ignore"):
            Z = np.broadcast_to(np.asarray(fn(X, Y), dtype=float), X.shape).copy()
        Z[np.abs(Z) > 1e9] = np.nan
        fig = Figure(figsize=(6.6, 4.9), dpi=100)
        ax = fig.add_subplot(111, projection="3d")
        self._style(fig, ax, three_d=True)
        ax.plot_surface(X, Y, Z, cmap=kw.get("cmap", "viridis"), linewidth=0, antialiased=True, alpha=0.95)
        ax.set_xlabel(str(xv))
        ax.set_ylabel(str(yv))
        fig.tight_layout()
        return self._save(fig)

    def _parametric(self, xe, ye, rng, **kw):
        np, Figure = self._mpl()
        t, lo, hi = self._range(rng)
        ts = np.linspace(lo, hi, 1200)
        fx = sp.lambdify(t, sp.sympify(xe), modules="numpy")
        fy = sp.lambdify(t, sp.sympify(ye), modules="numpy")
        with np.errstate(all="ignore"):
            xs = np.broadcast_to(np.asarray(fx(ts), dtype=float), ts.shape)
            ys = np.broadcast_to(np.asarray(fy(ts), dtype=float), ts.shape)
        fig = Figure(figsize=(5.2, 4.6), dpi=100)
        ax = fig.add_subplot(111)
        th = self._style(fig, ax)
        ax.plot(xs, ys, color=th["cycle"][0], linewidth=2.2)
        ax.set_aspect("equal", adjustable="datalim")
        ax.set_xlabel("x")
        ax.set_ylabel("y")
        fig.tight_layout()
        return self._save(fig)

    def _polar(self, r, rng, **kw):
        th_var, lo, hi = rng
        r = sp.sympify(r)
        return self._parametric(r * sp.cos(th_var), r * sp.sin(th_var), rng)


# ---------------------------------------------------------------- self test
def selftest():
    cases = [
        "2x + 3y", "sin^2(x) + cos^2(x)", "solve(x^2 - 5*x + 6 = 0, x)",
        "solve([x + y = 5, x - y = 1], [x, y])", "diff(sin(x)*exp(x), x)",
        "integrate(x^2*sin(x), x)", "limit(sin(x)/x, x, 0)", "series(cos(x), x, 0, 6)",
        "dsolve(f(x).diff(x, 2) + w^2*f(x), f(x))", "a, b = 3, 4; sqrt(a^2 + b^2)",
        "g2(v) := 1/2*m*v^2", "A = Matrix([[1, 2], [3, 4]]); A.det(); A.inv()",
        "(x^2 + y).subs(x, 3)", "2π + θ", "x² + x³", "numer(pi, 30)", "sqrt(2)",
    ]
    en = Engine()
    bad = 0
    for text in cases:
        for stmt, _ in split_statements(text):
            r = en.evaluate(stmt, en.next_label())
            flag = "FAIL" if r.kind == "error" else "ok"
            bad += flag == "FAIL"
            print("%-4s %-45s %s" % (flag, stmt, r.text.replace("\n", " | ")[:60]))
    print("engine self-test:", "PROBLEMS" if bad else "all good", "(sympy %s)" % sp.__version__)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(selftest())
SS_EOF
cat > "$APP/studio_syntax.py" <<'SS_EOF'
import re
import sympy as sp
import studio_engine as eng

def integrate(f, x=None, a=None, b=None):
    if x is None:
        return sp.integrate(f)
    return sp.integrate(f, x if a is None else (x, a, b))

def limit(f, x, a, d=None):
    return sp.limit(f, x, a, {"plus": "+", "minus": "-"}.get(str(d), "+-" if a.is_finite else "+"))

def solve(eqs, v=None):
    r = sp.solve(eqs, v, dict=True) if v is not None else sp.solve(eqs, dict=True)
    out = [[sp.Eq(k, val, evaluate=False) for k, val in d.items()] for d in r]
    return [i for d in out for i in d] if all(len(d) == 1 for d in out) else out

def subst(a, b, c=None):
    return b.subs(a.lhs, a.rhs) if c is None else c.subs(b, a)

def ev(e, *flags):
    for f in flags:
        if isinstance(f, sp.Eq):
            e = e.subs(f.lhs, f.rhs)
    e = e.doit()
    return sp.N(e) if any(str(f) == "numer" for f in flags) else e

def qdiff(y, x, n=1):
    return sp.Function(str(y))(x).diff(x, n)

def ode2(eq, y, x):
    f = sp.Function(str(y))(x)
    return sp.dsolve(eq.subs(y, f), f)

FUNCS = dict(
    integrate=integrate, limit=limit, solve=solve, linsolve=solve, subst=subst, ev=ev, qdiff=qdiff, ode2=ode2,
    taylor=lambda f, x, a, n: sp.series(f, x, a, int(n) + 1).removeO(),
    sum=lambda f, k, a, b: sp.summation(f, (k, a, b)), product=lambda f, k, a, b: sp.product(f, (k, a, b)),
    ratsimp=lambda e: sp.cancel(sp.together(e)), fullratsimp=sp.simplify, radcan=lambda e: sp.radsimp(sp.simplify(e)),
    trigsimp=sp.trigsimp, trigreduce=sp.trigsimp, trigexpand=sp.expand_trig, partfrac=sp.apart,
    float=sp.N, bfloat=sp.N, rhs=lambda e: e.rhs, lhs=lambda e: e.lhs,
    num=lambda e: sp.fraction(sp.together(e))[0], denom=lambda e: sp.fraction(sp.together(e))[1],
    matrix=lambda *r: sp.Matrix(list(r)), determinant=lambda m: m.det(), invert=lambda m: m.inv(),
    transpose=lambda m: m.T, rank=lambda m: m.rank(), ident=lambda n: sp.eye(int(n)),
    eigenvalues=lambda m: [list(m.eigenvals()), list(m.eigenvals().values())],
    charpoly=lambda m, x: (m - x * sp.eye(m.rows)).det(),
    makelist=lambda f, k, a, b: [f.subs(k, i) for i in range(int(a), int(b) + 1)],
    length=len, first=lambda l: l[0], last=lambda l: l[-1], append=lambda *l: sum((list(i) for i in l), []),
    primep=sp.isprime, ifactors=lambda n: [list(i) for i in sp.factorint(n).items()], mod=sp.Mod,
    cabs=sp.Abs, carg=sp.arg, realpart=sp.re, imagpart=sp.im, rectform=lambda e: sp.expand(e, complex=True),
    polarform=lambda e: sp.Abs(e) * sp.exp(sp.I * sp.arg(e), evaluate=False),
    logcontract=lambda e: sp.logcombine(e, force=True))

_reset, _pre, _split = eng.Engine.reset, eng.preprocess, eng.split_statements

def reset(self):
    _reset(self)
    d = dict(FUNCS)
    d["plot2d"] = d["wxplot2d"] = lambda f, r, *o: self.ns["plot"](*(f if isinstance(f, list) else [f]), tuple(r))
    d["wxplot3d"] = lambda f, a, b, *o: self.ns["plot3d"](f, tuple(a), tuple(b))
    self.ns.update(d)
    self._base.update(d)

def preprocess(s):
    s = s.replace("^^", "**").replace(" . ", "*")
    s = re.sub(r"\bminf\b", "(-oo)", s)
    s = re.sub(r"\binf\b", "oo", s)
    s = re.sub(r"^\s*([A-Za-z_]\w*)\s*:(?!=)", r"\1 = ", s)
    return _pre(re.sub(r"%(?![A-Za-z0-9_])", "ans", s))

def split(text):
    return _split(re.sub(r"/\*.*?\*/", "", text, flags=re.S).replace("'diff(", "qdiff("))

eng.Engine.reset, eng.preprocess, eng.split_statements = reset, preprocess, split
SS_EOF
cat > "$APP/studio_wx.py" <<'SS_EOF'
import atexit, re, shutil, sys
import sympy_studio as old
from sympy_studio import Gtk, Gdk, GdkPixbuf, eng

def P(d, c="#2563eb"):
    return '<path d="%s" fill="none" stroke="%s" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>' % (d, c)

def T(s, c):
    return ('<rect width="24" height="24" rx="5" fill="%s"/><text x="12" y="17" font-size="%d" font-family="DejaVu Sans" '
            'font-weight="bold" text-anchor="middle" fill="#fff">%s</text>' % (c, 15 if len(s) < 3 else 9, s))

def svg(body, size=22):
    ld = GdkPixbuf.PixbufLoader.new_with_type("svg")
    ld.write(('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24">%s</svg>'
              % (size, size, body)).encode())
    ld.close()
    return Gtk.Image.new_from_pixbuf(ld.get_pixbuf())

def button(body, label=None, tip=None, cb=None):
    b = Gtk.Button(label=label)
    b.set_image(svg(body))
    b.set_always_show_image(True)
    b.set_tooltip_text(tip or label)
    b.get_style_context().add_class("ss-btn")
    if cb:
        b.connect("clicked", lambda *_: cb())
    return b

TOKEN = re.compile(r"(?P<num>\d+(\.\d+)?)|(?P<fun>[A-Za-z_]\w*(?=\())|(?P<con>\b(pi|oo|E|I)\b|[π∞])|"
                   r"(?P<var>[A-Za-z_α-ωΔ]\w*)|(?P<op>[-+*/^=<>:!√])")
COLORS = {False: dict(num="#d9480f", fun="#1c64f2", con="#059669", var="#7c3aed", op="#c2185b"),
          True: dict(num="#ffa94d", fun="#74c0fc", con="#63e6be", var="#d0bfff", op="#faa2c1")}

def find(label, items=None):
    for it in items if items is not None else [e for _, m in old.MENUS for e in m]:
        if it and it[0] == label:
            return it
        if it and isinstance(it[1], list):
            r = find(label, it[1])
            if r:
                return r

class Cell(Gtk.Box):
    def __init__(self, app):
        Gtk.Box.__init__(self, spacing=8)
        self.results = []
        self.get_style_context().add_class("cell")
        self.prompt = Gtk.Label(label="-->", xalign=1, yalign=0)
        self.prompt.set_width_chars(7)
        self.prompt.set_margin_top(6)
        self.pack_start(self.prompt, False, False, 0)
        col = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.view = Gtk.TextView(wrap_mode=Gtk.WrapMode.WORD_CHAR, left_margin=6, top_margin=6, bottom_margin=6)
        self.view.get_style_context().add_class("ss-in")
        self.buf = self.view.get_buffer()
        for k in COLORS[False]:
            self.buf.create_tag(k)
        self.buf.connect("changed", lambda *_: self.paint(app.dark))
        self.view.connect("key-press-event", app._on_key)
        self.view.connect("focus-in-event", lambda *_: setattr(app, "cur", self))
        # typeset picture of the input (integral sign, d/dx); click it to edit the text again
        self.pic = Gtk.EventBox()
        self.pic.set_no_show_all(True)
        self.pic.set_tooltip_text("Click to edit")
        self.pic_img = Gtk.Image(xalign=0, margin_top=4, margin_bottom=4, margin_left=6)
        self.pic.add(self.pic_img)
        self.pic.connect("button-press-event", lambda *_: self.edit())
        self.out = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        col.pack_start(self.view, False, False, 0)
        col.pack_start(self.pic, False, False, 0)
        col.pack_start(self.out, False, False, 0)
        self.pack_start(col, True, True, 0)

    def text(self):
        return self.buf.get_text(self.buf.get_start_iter(), self.buf.get_end_iter(), True)

    def typeset(self, path):
        """Show a picture of the input (e.g. the integral sign) instead of the plain text."""
        try:
            self.pic_img.set_from_file(path)
        except Exception:
            return
        self.view.hide()
        self.pic_img.show()
        self.pic.show()

    def untypeset(self):
        self.pic.hide()
        self.view.show()

    def edit(self):
        self.untypeset()
        self.view.grab_focus()

    def paint(self, dark):
        for k, c in COLORS[dark].items():
            self.buf.get_tag_table().lookup(k).set_property("foreground", c)
        self.buf.remove_all_tags(self.buf.get_start_iter(), self.buf.get_end_iter())
        for m in TOKEN.finditer(self.text()):
            self.buf.apply_tag_by_name(m.lastgroup, self.buf.get_iter_at_offset(m.start()),
                                       self.buf.get_iter_at_offset(m.end()))

class Studio(old.Studio):
    cur = None
    ib = property(lambda s: s.cur.buf)
    iv = property(lambda s: s.cur.view)

    def _build(self):
        self.cfg["side_r"] = False
        self.accel = Gtk.AccelGroup()
        self.add_accel_group(self.accel)
        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        root.get_style_context().add_class("ss-root")
        self.add(root)
        self.spin_to = Gtk.SpinButton.new_with_range(0, 3600, 10)
        self.spin_to.set_value(self.cfg["timeout"])
        self.spin_dg = Gtk.SpinButton.new_with_range(5, 1000, 1)
        self.spin_dg.set_value(self.engine.digits)
        self.tgl_dark = Gtk.ToggleButton(active=self.dark, image=svg(P("M20 14A8 8 0 1 1 10 4a7 7 0 0 0 10 10z", "#7c3aed")))
        self.tgl_dark.connect("toggled", lambda w: self.set_dark(w.get_active()))
        self.spinner = Gtk.Spinner()
        root.pack_start(self._menubar(), False, False, 0)
        bar = Gtk.Box(spacing=4)
        bar.get_style_context().add_class("ss-bar")
        for d, tip, cb in (
                (P("M6 3h8l4 4v14H6zM12 11v6M9 14h6"), "New", self.new_session),
                (P("M3 6h6l2 2h10v11H3z", "#d97706"), "Open", self.open_session),
                (P("M5 4h12l2 2v14H5zM8 4v5h7V4M8 20v-6h8v6"), "Save", self.save_session),
                (P("M9 9h11v11H9zM5 15V4h11"), "Copy result", lambda: self.copy_last(False)),
                (P("M12 5v14M5 12h14", "#059669"), "New cell", lambda: self.new_cell().view.grab_focus()),
                (P("M5 7h14M9 7V4h6v3M7 7l1 13h8l1-13", "#dc2626"), "Delete cell", self.delete_cell)):
            bar.pack_start(button(d, None, tip, cb), False, False, 0)
        bar.pack_start(button(P("M7 4l13 8-13 8z", "#059669"), "Run", "Shift+Enter", self.evaluate_input), False, False, 8)
        self.btn_stop = button(P("M6 6h12v12H6z", "#dc2626"), None, "Stop", self.stop_run)
        self.btn_stop.set_sensitive(False)
        bar.pack_start(self.btn_stop, False, False, 0)
        bar.pack_start(self.spinner, False, False, 4)
        bar.pack_end(self.tgl_dark, False, False, 0)
        root.pack_start(bar, False, False, 0)
        body = Gtk.Box()
        root.pack_start(body, True, True, 0)
        self.side_l = self.math_panel()
        body.pack_start(self.side_l, False, False, 0)
        sw = Gtk.ScrolledWindow()
        sw.get_style_context().add_class("sheet")
        self.sheet = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6, margin=10)
        sw.add(self.sheet)
        self.sheet.set_focus_vadjustment(sw.get_vadjustment())
        body.pack_start(sw, True, True, 0)
        self.side_r = self._rightpanel()
        body.pack_start(self.side_r, False, False, 0)
        self.status = Gtk.Label(xalign=0)
        self.status.get_style_context().add_class("ss-status")
        root.pack_start(self.status, False, False, 0)

    def math_panel(self):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6, margin=8)
        def grid(items, cols):
            g = Gtk.Grid(column_spacing=4, row_spacing=4, column_homogeneous=True)
            for i, b in enumerate(items):
                g.attach(b, i % cols, i // cols, 1, 1)
            box.pack_start(g, False, False, 0)
        quick = [button(T(i, "#2563eb"), n, cb=lambda f=f: self.apply(f)) for n, i, f in (
            ("Simplify", "=", "simplify"), ("Factor", "()", "factor"),
            ("Expand", "ab", "expand"), ("Trig", "sin", "trigsimp"), ("Decimal", "1.5", "numer"))]
        forms = [button(T(i, "#7c3aed"), n, cb=lambda l=l: self._calc(find(l))) for n, i, l in (
            ("Solve", "x=", "Solve equation…"), ("Diff", "∂", "Differentiate…"),
            ("Integral", "∫", "Integrate (indefinite)…"), ("Limit", "lim", "Limit…"),
            ("Series", "Σ", "Series expansion…"), ("Matrix", "[ ]", "Enter matrix…"),
            ("Plot 2D", "∿", "Plot 2D…"), ("Plot 3D", "3D", "3D surface…"))]
        grid(quick + forms, 2)
        box.pack_start(Gtk.Label(label="Symbols", xalign=0), False, False, 0)
        syms = []
        for s in "π ∞ √ ^ ( ) = θ α β λ Δ".split():
            b = Gtk.Button(label=s)
            b.get_style_context().add_class("ss-btn")
            b.connect("clicked", lambda _w, s=s: self.insert_snippet("√(" if s == "√" else s, False))
            syms.append(b)
        grid(syms, 4)
        sc = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER, propagate_natural_width=True)
        sc.add(box)
        return sc

    def apply(self, fn):
        t = self.cur.text().strip()
        self.run_code("%s(%s)" % (fn, t if t and not self.cur.results else "ans"))

    def new_cell(self):
        c = Cell(self)
        self.sheet.pack_start(c, False, False, 0)
        c.show_all()
        return c

    def delete_cell(self):
        if self.busy:
            return
        c = self.cur
        self.log = [r for r in self.log if r not in c.results]
        c.destroy()
        cells = self.sheet.get_children()
        self.cur = cells[-1] if cells else self.new_cell()
        self.cur.view.grab_focus()

    def _banner(self):
        self.cur = self.new_cell()

    def clear_worksheet(self):
        for c in self.sheet.get_children():
            c.destroy()
        self.log, self.last = [], None
        self._banner()
        self.cur.view.grab_focus()

    def evaluate_input(self):
        t = self.cur.text().strip()
        if t:
            self.run_code(t)

    def run_code(self, text):
        if self.busy or not eng.split_statements(text):
            return False
        c = self.cur
        if c.text().strip() != text.strip():
            if c.text().strip():
                c = self.new_cell()
            c.buf.set_text(text)
        self.log = [r for r in self.log if r not in c.results]
        c.results = []
        for w in c.out.get_children():
            w.destroy()
        c.untypeset()
        self.run_cell = c
        return old.Studio.run_code(self, text)

    def _ui_input(self, n, stmt, suppress):
        if not self.run_cell.results:
            self.run_cell.prompt.set_text("(%%i%d)" % n)
        return False

    def _write_output(self, res):
        self.run_cell.results.append(res)
        self.show_result(self.run_cell, res)

    def show_result(self, c, res):
        pic = getattr(res, "in_img", None)
        if pic and len(eng.split_statements(c.text())) == 1:
            path = pic.get("dark" if self.dark else "light")
            if path:
                c.typeset(path)
        if res.kind == "none" or res.suppress:
            return
        row = Gtk.Box(spacing=8)
        row.pack_start(Gtk.Label(label="✖" if res.kind == "error" else "(%%o%d)" % res.n, yalign=0), False, False, 0)
        path = res.plot if res.kind == "plot" else (
            res.img.get("dark" if self.dark else "light") if self.render_math else None)
        if path:
            w = Gtk.Image.new_from_file(path)
        else:
            w = Gtk.Label(label="\n".join(res.printed + [res.text]), xalign=0, selectable=True)
            w.get_style_context().add_class("err" if res.kind == "error" else "res")
            w.set_line_wrap(res.kind in ("error", "text"))
        row.pack_start(w, False, False, 0)
        c.out.pack_start(row, False, False, 0)
        if res.approx:
            c.out.pack_start(Gtk.Label(label=res.approx, xalign=0), False, False, 0)
        c.out.show_all()

    def _ui_done(self, token):
        old.Studio._ui_done(self, token)
        cells = self.sheet.get_children()
        c = self.run_cell
        if c not in cells:
            return False
        i = cells.index(c)
        nxt = cells[i + 1] if i + 1 < len(cells) else self.new_cell()
        nxt.view.grab_focus()
        return False

    def _scroll_end(self):
        pass

    def _replay(self):
        for c in self.sheet.get_children():
            for w in c.out.get_children():
                w.destroy()
            for r in c.results:
                self.show_result(c, r)
            c.paint(self.dark)

    def _apply_theme(self):
        p = self.pal = old.DARK if self.dark else old.LIGHT
        css = old.make_css(p, self.font_pt) + (
            ".sheet, .sheet viewport { background-color: %(bg)s; }"
            ".cell { border-left: 3px solid %(accent)s; padding-left: 4px; }"
            ".sheet label { font-family: 'DejaVu Sans Mono'; }"
            ".sheet label.res { color: %(out)s; font-size: 13pt; }"
            ".sheet label.err { color: %(err)s; }" % p)
        prov = Gtk.CssProvider()
        prov.load_from_data(css.encode())
        scr = Gdk.Screen.get_default()
        if self.provider:
            Gtk.StyleContext.remove_provider_for_screen(scr, self.provider)
        Gtk.StyleContext.add_provider_for_screen(scr, prov, 600)
        self.provider = prov
        self.engine.theme = "dark" if self.dark else "light"

if __name__ == "__main__":
    if Gdk.Screen.get_default() is None:
        sys.exit("No display. Run this inside the XFCE desktop.")
    atexit.register(shutil.rmtree, eng.CACHE_DIR, True)
    win = Studio()
    win.connect("destroy", Gtk.main_quit)
    Gtk.main()
SS_EOF
cat > "$APP/sympy_studio.py" <<'SS_EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""SymPy Studio - a native desktop front-end for SymPy (GTK 3)."""
import atexit
import ctypes
import json
import os
import shutil
import sys
import threading

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.environ.setdefault("NO_AT_BRIDGE", "1")

try:
    import gi
    gi.require_version("Gtk", "3.0")
    gi.require_version("Gdk", "3.0")
    from gi.repository import Gdk, GdkPixbuf, GLib, Gtk, Pango
except Exception as exc:
    sys.exit("GTK 3 / PyGObject is not available (%s).\nRun the SymPy Studio installer again." % exc)
try:
    import studio_engine as eng
except Exception as exc:
    sys.exit("SymPy is not available (%s).\nRun the SymPy Studio installer again." % exc)

APP, VERSION = "SymPy Studio", "2.0"
CONFIG_FILE = os.path.join(GLib.get_user_config_dir(), "sympy_studio", "settings.json")
DEFAULTS = dict(dark=False, math=True, font=12, digits=15, timeout=120, side_l=True, side_r=True, w=1180, h=760)

LIGHT = dict(bg="#fbfcfe", panel="#eef2f8", fg="#1f2937", out="#0f172a", inp="#1d4ed8", lab_i="#7c3aed",
             lab_o="#059669", err="#b91c1c", muted="#6b7280", accent="#2563eb", border="#cbd5e1",
             btn="#ffffff", btn_h="#e0e9ff", sel="#bfdbfe", stop="#dc2626")
DARK = dict(bg="#11131c", panel="#181b27", fg="#e5e7eb", out="#e6edf3", inp="#7aa2f7", lab_i="#bb9af7",
            lab_o="#9ece6a", err="#f7768e", muted="#8b93a7", accent="#4f7de0", border="#2c3248",
            btn="#222639", btn_h="#2c3452", sel="#2f3b66", stop="#c2415d")


def make_css(p, pt):
    d = dict(p, pt=pt)
    return """
.ss-root { background-color: %(panel)s; }
.ss-root label { color: %(fg)s; }
menubar { background-color: %(panel)s; color: %(fg)s; border-bottom: 1px solid %(border)s; }
menubar > menuitem { color: %(fg)s; padding: 3px 10px; }
.ss-bar { background-color: %(panel)s; border-bottom: 1px solid %(border)s; padding: 5px 8px; }
.ss-side { background-color: %(panel)s; }
.ss-ws, .ss-ws text { background-color: %(bg)s; color: %(out)s; }
.ss-in, .ss-in text { background-color: %(bg)s; color: %(inp)s; }
.ss-ws, .ss-in { font-family: "DejaVu Sans Mono", "Noto Sans Mono", "Liberation Mono", monospace; font-size: %(pt)dpt; }
.ss-ws text selection, .ss-in text selection { background-color: %(sel)s; color: %(fg)s; }
button.ss-btn, button.ss-pal { background-image: none; background-color: %(btn)s; color: %(fg)s;
    border: 1px solid %(border)s; border-radius: 6px; box-shadow: none; text-shadow: none;
    padding: 3px 9px; min-height: 0; }
button.ss-pal { padding: 2px 8px; margin: 1px 0; }
button.ss-btn:hover, button.ss-pal:hover { background-color: %(btn_h)s; border-color: %(accent)s; }
button.ss-btn label, button.ss-pal label { color: %(fg)s; }
button.ss-run { background-color: %(accent)s; border-color: %(accent)s; padding: 4px 16px; }
button.ss-run label { color: #ffffff; font-weight: bold; }
button.ss-stop { background-color: %(stop)s; border-color: %(stop)s; padding: 4px 12px; }
button.ss-stop label { color: #ffffff; font-weight: bold; }
button.ss-stop:disabled { background-color: %(btn)s; border-color: %(border)s; }
button.ss-stop:disabled label { color: %(muted)s; }
.ss-hint { color: %(muted)s; }
.ss-status { background-color: %(panel)s; border-top: 1px solid %(border)s; padding: 3px 10px; }
.ss-status label, label.ss-hint { color: %(muted)s; }
.ss-side expander title { font-weight: bold; }
.ss-side treeview { background-color: %(bg)s; color: %(out)s; }
.ss-side treeview:selected { background-color: %(accent)s; color: #ffffff; }
notebook > header { background-color: %(panel)s; }
notebook tab { padding: 4px 10px; }
notebook tab label { color: %(fg)s; }
""" % d


# (label, snippet, mode)  mode: r = replace the input box, i = insert at cursor
PALETTE = [
    ("Algebra & equations", [
        ("Solve equation", "solve(x^2 - 5*x + 6 = 0, x)", "r"),
        ("Solve system", "solve([x + y = 5, x - y = 1], [x, y])", "r"),
        ("Solve inequality", "solve(x^2 - 4 > 0, x)", "r"),
        ("Simplify", "simplify((x^2 - 1)/(x - 1))", "r"),
        ("Expand", "expand((x + y)^3)", "r"),
        ("Factor", "factor(x^3 - y^3)", "r"),
        ("Partial fractions", "apart(1/(x^2 - 1), x)", "r"),
        ("Together", "together(1/x + 1/y)", "r"),
        ("Collect terms", "collect(x*y + x - 3 + 2*x^2 - z*x^2 + x^3, x)", "r"),
        ("Polynomial roots", "roots(x^3 - 6*x^2 + 11*x - 6, x)", "r"),
        ("Substitute", "(x^2 + y).subs(x, 3)", "r"),
        ("Complex modulus", "abs(3 + 4*I)", "r"),
        ("Define function", "f(x) := x^2 + 1", "r"),
    ]),
    ("Trig, exp & log", [
        ("Trig simplify", "trigsimp(sin(x)^2 + cos(x)^2)", "r"),
        ("Expand trig", "expand_trig(sin(2*x) + cos(2*x))", "r"),
        ("sin → exp", "sin(x).rewrite(exp)", "r"),
        ("Expand log", "expand_log(log(x*y^2), force=True)", "r"),
        ("Euler identity", "exp(I*pi) + 1", "r"),
    ]),
    ("Calculus", [
        ("Derivative d/dx", "diff(sin(x)*exp(x), x)", "r"),
        ("Higher derivative", "diff(x^4, x, 2)", "r"),
        ("Partial derivative", "diff(x^2*y^3, x, y)", "r"),
        ("Indefinite integral", "integrate(x^2*sin(x), x)", "r"),
        ("Definite integral", "integrate(exp(-x^2), (x, -oo, oo))", "r"),
        ("Double integral", "integrate(x*y, (x, 0, 1), (y, 0, 2))", "r"),
        ("Limit", "limit(sin(x)/x, x, 0)", "r"),
        ("Limit at infinity", "limit((1 + 1/x)^x, x, oo)", "r"),
        ("Taylor series", "series(cos(x), x, 0, 6)", "r"),
        ("Infinite sum", "summation(1/n^2, (n, 1, oo))", "r"),
        ("Product", "product(k, (k, 1, 5))", "r"),
        ("Laplace transform", "laplace_transform(sin(a*t), t, s, noconds=True)", "r"),
        ("Inverse Laplace", "inverse_laplace_transform(1/(s^2 + 1), s, t)", "r"),
        ("Fourier transform", "fourier_transform(exp(-x^2), x, k)", "r"),
        ("ODE (2nd order)", "dsolve(f(x).diff(x, 2) + w^2*f(x) = 0, f(x))", "r"),
        ("ODE with initial value", "dsolve(f(x).diff(x) + f(x) = x, f(x), ics={f(0): 1})", "r"),
    ]),
    ("Matrix & vectors", [
        ("Define matrix", "A = Matrix([[1, 2], [3, 4]])", "r"),
        ("Determinant", "A.det()", "r"),
        ("Inverse", "A.inv()", "r"),
        ("Transpose", "A.T", "r"),
        ("Eigenvalues", "A.eigenvals()", "r"),
        ("Eigenvectors", "A.eigenvects()", "r"),
        ("Row reduce (rref)", "A.rref()", "r"),
        ("Char. polynomial", "A.charpoly(lam).as_expr()", "r"),
        ("Symbolic 2x2 det", "Matrix([[a, b], [c, d]]).det()", "r"),
        ("Linear system", "linsolve(Matrix([[1, 1, 5], [1, -1, 1]]), x, y)", "r"),
        ("Cross product", "cross([1, 2, 3], [4, 5, 6])", "r"),
        ("Dot product", "dot([1, 2, 3], [4, 5, 6])", "r"),
        ("Gradient", "grad(x^2*y + z, [x, y, z])", "r"),
        ("Divergence", "divergence([x*y, y*z, z*x], [x, y, z])", "r"),
        ("Curl", "curl([y, -x, 0], [x, y, z])", "r"),
        ("Jacobian", "jac([x*y, x + y], [x, y])", "r"),
        ("Hessian", "hessian(x^3*y, [x, y])", "r"),
    ]),
    ("Numbers", [
        ("Numeric value", "numer(pi, 50)", "r"),
        ("Numeric solve", "nsolve(cos(x) - x, x, 1)", "r"),
        ("Prime factors", "factorint(360)", "r"),
        ("Is prime?", "isprime(97)", "r"),
        ("Primes up to 50", "list(primerange(1, 50))", "r"),
        ("GCD / LCM", "gcd(48, 18), lcm(4, 6)", "r"),
        ("Binomial", "binomial(10, 3)", "r"),
        ("Factorial", "factorial(20)", "r"),
        ("Divisors", "divisors(60)", "r"),
    ]),
    ("Physics", [
        ("v = v0 + a t", "solve(Eq(v, v0 + a*t), t)", "r"),
        ("Position (const. a)", "integrate(integrate(a, t) + v0, t) + s0", "r"),
        ("v² relation", "solve(Eq(v^2, v0^2 + 2*a*(s - s0)), s)", "r"),
        ("Projectile range", "trigsimp(2*v0^2*sin(theta)*cos(theta)/g)", "r"),
        ("Kinetic energy", "expand(m*(v0 + a*t)^2/2)", "r"),
        ("Spring work", "integrate(k*x, (x, 0, d))", "r"),
        ("Escape velocity", "solve(Eq(m*v^2/2, G*M*m/R), v)", "r"),
        ("Pendulum ODE", "dsolve(theta(t).diff(t, 2) + g/L*theta(t), theta(t))", "r"),
        ("Damped oscillator", "dsolve(x(t).diff(t, 2) + 2*gamma*x(t).diff(t) + w^2*x(t), x(t))", "r"),
        ("Euler-Lagrange", "euler_lagrange(m*x(t).diff(t)^2/2 - k*x(t)^2/2, x(t), t)", "r"),
        ("RC discharge", "dsolve(Eq(R*q(t).diff(t) + q(t)/C, 0), q(t))", "r"),
        ("Lorentz factor", "series(1/sqrt(1 - v^2/c^2), v, 0, 6)", "r"),
        ("Ideal gas law", "solve(Eq(P*V, n*R*T), T)", "r"),
        ("Parallel resistors", "simplify(1/(1/R1 + 1/R2))", "r"),
    ]),
    ("Constants (SI)", [
        ("c  speed of light", "const.c", "i"), ("G  gravitation", "const.G", "i"),
        ("h  Planck", "const.h", "i"), ("ħ  hbar", "const.hbar", "i"),
        ("k_B  Boltzmann", "const.k_B", "i"), ("e  elementary charge", "const.e", "i"),
        ("N_A  Avogadro", "const.N_A", "i"), ("R  gas constant", "const.R", "i"),
        ("ε0  permittivity", "const.eps0", "i"), ("μ0  permeability", "const.mu0", "i"),
        ("m_e  electron mass", "const.m_e", "i"), ("m_p  proton mass", "const.m_p", "i"),
        ("g  gravity", "const.g", "i"),
    ]),
    ("Plots", [
        ("Plot sin & cos", "plot(sin(x), cos(x), (x, -2*pi, 2*pi))", "r"),
        ("Plot cubic", "plot(x^3 - 3*x, (x, -3, 3))", "r"),
        ("Plot with y-limits", "plot(tan(x), (x, -5, 5), ylim=(-10, 10))", "r"),
        ("3D surface", "plot3d(sin(x)*cos(y), (x, -3, 3), (y, -3, 3))", "r"),
        ("Parametric curve", "parametric(cos(t), sin(2*t), (t, 0, 2*pi))", "r"),
        ("Polar curve", "polar(1 + cos(theta), (theta, 0, 2*pi))", "r"),
    ]),
]

SYMBOLS = [("π", "pi"), ("∞", "oo"), ("√", "sqrt("), ("^", "^"), ("θ", "theta"), ("ω", "omega"),
           ("α", "alpha"), ("β", "beta"), ("λ", "lam"), ("μ", "mu"), ("Δ", "Delta"), ("φ", "phi"),
           ("∫", "integrate("), ("∂", "diff("), ("Σ", "summation("), ("≈", "numer(")]

E1 = ("Expression", "")


def F(label, title, fields, tmpl):
    return (label, title, fields, tmpl)


MENUS = [
    ("_Algebra", [
        F("Solve equation…", "Solve equation", [("Equation (use =)", "x^2 - 5*x + 6 = 0"), ("Variable", "x")], "solve({0}, {1})"),
        F("Solve system…", "Solve system", [("Equations (comma separated)", "x + y = 5, x - y = 1"), ("Unknowns", "x, y")], "solve([{0}], [{1}])"),
        F("Solve inequality…", "Solve inequality", [("Inequality", "x^2 - 4 > 0"), ("Variable", "x")], "solve({0}, {1})"),
        F("Numeric solve (nsolve)…", "Numeric solve", [("Expression = 0", "cos(x) - x"), ("Variable", "x"), ("Initial guess", "1")], "nsolve({0}, {1}, {2})"),
        F("Polynomial roots…", "Polynomial roots", [("Polynomial", "x^3 - 6*x^2 + 11*x - 6"), ("Variable", "x")], "roots({0}, {1})"),
        None,
        F("Simplify…", "Simplify", [("Expression", "(x^2 - 1)/(x - 1)")], "simplify({0})"),
        F("Expand…", "Expand", [("Expression", "(x + y)^3")], "expand({0})"),
        F("Factor…", "Factor", [("Expression", "x^3 - y^3")], "factor({0})"),
        F("Partial fractions…", "Partial fractions", [("Expression", "1/(x^2 - 1)"), ("Variable", "x")], "apart({0}, {1})"),
        F("Together…", "Together", [("Expression", "1/x + 1/y")], "together({0})"),
        F("Cancel…", "Cancel", [("Expression", "(x^2 - 1)/(x - 1)")], "cancel({0})"),
        F("Collect…", "Collect", [("Expression", "a*x^2 + b*x^2 + c*x"), ("Variable", "x")], "collect({0}, {1})"),
        F("Substitute…", "Substitute", [("Expression", "x^2 + y"), ("Variable", "x"), ("Value", "3")], "({0}).subs({1}, {2})"),
        None,
        ("Trigonometry", [
            F("Simplify trig…", "Simplify trig", [("Expression", "sin(x)^2 + cos(x)^2")], "trigsimp({0})"),
            F("Expand trig…", "Expand trig", [("Expression", "sin(2*x)")], "expand_trig({0})"),
            F("Rewrite as exp…", "Rewrite as exp", [("Expression", "cos(x)")], "({0}).rewrite(exp)"),
            F("Rewrite as sin/cos…", "Rewrite as sin/cos", [("Expression", "exp(I*x)")], "({0}).rewrite(cos)"),
        ]),
        ("Logs & powers", [
            F("Expand log…", "Expand log", [("Expression", "log(x*y^2)")], "expand_log({0}, force=True)"),
            F("Combine log…", "Combine log", [("Expression", "log(x) + 2*log(y)")], "logcombine({0}, force=True)"),
            F("Simplify powers…", "Simplify powers", [("Expression", "x^a*x^b")], "powsimp({0})"),
        ]),
        ("Complex numbers", [
            F("Real & imaginary part…", "Complex parts", [("Expression", "(1 + 2*I)^2")], "({0}).as_real_imag()"),
            F("Modulus…", "Modulus", [("Expression", "3 + 4*I")], "abs({0})"),
            F("Conjugate…", "Conjugate", [("Expression", "3 + 4*I")], "conjugate({0})"),
        ]),
    ]),
    ("_Calculus", [
        F("Differentiate…", "Differentiate", [("Expression", "sin(x)*exp(x)"), ("Variable", "x"), ("Order", "1")], "diff({0}, {1}, {2})"),
        F("Integrate (indefinite)…", "Indefinite integral", [("Expression", "x^2*sin(x)"), ("Variable", "x")], "integrate({0}, {1})"),
        F("Integrate (definite)…", "Definite integral", [("Expression", "exp(-x^2)"), ("Variable", "x"), ("From", "-oo"), ("To", "oo")], "integrate({0}, ({1}, {2}, {3}))"),
        F("Double integral…", "Double integral", [("Expression", "x*y"), ("Variable 1", "x"), ("From", "0"), ("To", "1"), ("Variable 2", "y"), ("From", "0"), ("To", "2")], "integrate({0}, ({1}, {2}, {3}), ({4}, {5}, {6}))"),
        F("Limit…", "Limit", [("Expression", "sin(x)/x"), ("Variable", "x"), ("Point", "0"), ("Direction (+ - or +-)", "+")], "limit({0}, {1}, {2}, '{3}')"),
        F("Series expansion…", "Series", [("Expression", "cos(x)"), ("Variable", "x"), ("Point", "0"), ("Order", "6")], "series({0}, {1}, {2}, {3})"),
        F("Taylor polynomial…", "Taylor polynomial", [("Expression", "exp(x)"), ("Variable", "x"), ("Point", "0"), ("Order", "5")], "series({0}, {1}, {2}, {3}).removeO()"),
        F("Sum…", "Sum", [("Term", "1/n^2"), ("Index", "n"), ("From", "1"), ("To", "oo")], "summation({0}, ({1}, {2}, {3}))"),
        F("Product…", "Product", [("Term", "k"), ("Index", "k"), ("From", "1"), ("To", "5")], "product({0}, ({1}, {2}, {3}))"),
        None,
        ("Differential equations", [
            F("Solve ODE…", "Solve ODE", [("ODE (use =)", "f(x).diff(x, 2) + f(x) = 0"), ("Unknown function", "f(x)")], "dsolve({0}, {1})"),
            F("ODE with initial values…", "ODE with initial values", [("ODE (use =)", "f(x).diff(x) + f(x) = x"), ("Unknown function", "f(x)"), ("Conditions", "f(0): 1")], "dsolve({0}, {1}, ics={{{2}}})"),
        ]),
        ("Transforms", [
            F("Laplace transform…", "Laplace transform", [("Expression", "sin(a*t)"), ("From", "t"), ("To", "s")], "laplace_transform({0}, {1}, {2}, noconds=True)"),
            F("Inverse Laplace…", "Inverse Laplace", [("Expression", "1/(s^2 + 1)"), ("From", "s"), ("To", "t")], "inverse_laplace_transform({0}, {1}, {2})"),
            F("Fourier transform…", "Fourier transform", [("Expression", "exp(-x^2)"), ("From", "x"), ("To", "k")], "fourier_transform({0}, {1}, {2})"),
        ]),
        ("Vector calculus", [
            F("Gradient…", "Gradient", [("Scalar field", "x^2*y + z"), ("Variables", "x, y, z")], "grad({0}, [{1}])"),
            F("Divergence…", "Divergence", [("Vector field (comma separated)", "x*y, y*z, z*x"), ("Variables", "x, y, z")], "divergence([{0}], [{1}])"),
            F("Curl…", "Curl", [("Vector field (comma separated)", "y, -x, 0"), ("Variables", "x, y, z")], "curl([{0}], [{1}])"),
            F("Laplacian…", "Laplacian", [("Scalar field", "x^2 + y^2 + z^2"), ("Variables", "x, y, z")], "laplacian({0}, [{1}])"),
            F("Jacobian…", "Jacobian", [("Functions (comma separated)", "x*y, x + y"), ("Variables", "x, y")], "jac([{0}], [{1}])"),
            F("Hessian…", "Hessian", [("Scalar field", "x^3*y"), ("Variables", "x, y")], "hessian({0}, [{1}])"),
        ]),
    ]),
    ("_Matrix", [
        F("Enter matrix…", "@matrix", [], ""),
        F("Identity matrix…", "Identity matrix", [("Size", "3")], "eye({0})"),
        F("Zero matrix…", "Zero matrix", [("Rows", "2"), ("Columns", "3")], "zeros({0}, {1})"),
        None,
        F("Determinant…", "Determinant", [("Matrix", "A")], "({0}).det()"),
        F("Inverse…", "Inverse", [("Matrix", "A")], "({0}).inv()"),
        F("Transpose…", "Transpose", [("Matrix", "A")], "({0}).T"),
        F("Trace…", "Trace", [("Matrix", "A")], "({0}).trace()"),
        F("Rank…", "Rank", [("Matrix", "A")], "({0}).rank()"),
        F("Row reduce (rref)…", "Row reduce", [("Matrix", "A")], "({0}).rref()"),
        F("Eigenvalues…", "Eigenvalues", [("Matrix", "A")], "({0}).eigenvals()"),
        F("Eigenvectors…", "Eigenvectors", [("Matrix", "A")], "({0}).eigenvects()"),
        F("Characteristic polynomial…", "Characteristic polynomial", [("Matrix", "A")], "({0}).charpoly(lam).as_expr()"),
        F("Null space…", "Null space", [("Matrix", "A")], "({0}).nullspace()"),
        F("Diagonalize…", "Diagonalize", [("Matrix", "A")], "({0}).diagonalize()"),
        F("Matrix power…", "Matrix power", [("Matrix", "A"), ("Power", "3")], "({0})**({1})"),
        F("Solve A·x = b…", "Solve linear system", [("Matrix A", "A"), ("Vector b", "Matrix([5, 1])")], "({0}).LUsolve({1})"),
        None,
        F("Dot product…", "Dot product", [("Vector a", "1, 2, 3"), ("Vector b", "4, 5, 6")], "dot([{0}], [{1}])"),
        F("Cross product…", "Cross product", [("Vector a", "1, 2, 3"), ("Vector b", "4, 5, 6")], "cross([{0}], [{1}])"),
    ]),
    ("_Numeric", [
        F("Numeric value…", "Numeric value", [("Expression", "pi"), ("Digits", "30")], "numer({0}, {1})"),
        F("Set default precision…", "Precision", [("Digits", "15")], "set_digits({0})"),
        None,
        F("Prime factorization…", "Prime factorization", [("Integer", "360")], "factorint({0})"),
        F("Is prime?…", "Primality test", [("Integer", "97")], "isprime({0})"),
        F("Next prime…", "Next prime", [("After", "100")], "nextprime({0})"),
        F("Primes in range…", "Primes in range", [("From", "1"), ("To", "60")], "list(primerange({0}, {1}))"),
        F("GCD…", "GCD", [("a", "48"), ("b", "18")], "gcd({0}, {1})"),
        F("LCM…", "LCM", [("a", "4"), ("b", "6")], "lcm({0}, {1})"),
        F("Divisors…", "Divisors", [("Integer", "60")], "divisors({0})"),
        F("Binomial…", "Binomial", [("n", "10"), ("k", "3")], "binomial({0}, {1})"),
        F("Factorial…", "Factorial", [("n", "20")], "factorial({0})"),
        F("Modular inverse…", "Modular inverse", [("a", "3"), ("modulus", "11")], "mod_inverse({0}, {1})"),
    ]),
    ("_Plot", [
        F("Plot 2D…", "Plot 2D", [("Expressions (comma separated)", "sin(x), cos(x)"), ("Variable", "x"), ("From", "-2*pi"), ("To", "2*pi")], "plot({0}, ({1}, {2}, {3}))"),
        F("Plot 2D with y-limits…", "Plot 2D", [("Expressions (comma separated)", "tan(x)"), ("Variable", "x"), ("From", "-5"), ("To", "5"), ("y min", "-10"), ("y max", "10")], "plot({0}, ({1}, {2}, {3}), ylim=({4}, {5}))"),
        F("3D surface…", "3D surface", [("z = f(x, y)", "sin(x)*cos(y)"), ("x from", "-3"), ("x to", "3"), ("y from", "-3"), ("y to", "3")], "plot3d({0}, (x, {1}, {2}), (y, {3}, {4}))"),
        F("Parametric curve…", "Parametric curve", [("x(t)", "cos(t)"), ("y(t)", "sin(2*t)"), ("t from", "0"), ("t to", "2*pi")], "parametric({0}, {1}, (t, {2}, {3}))"),
        F("Polar curve…", "Polar curve", [("r(theta)", "1 + cos(theta)"), ("from", "0"), ("to", "2*pi")], "polar({0}, (theta, {1}, {2}))"),
    ]),
    ("P_hysics", [
        F("Formula solver…", "Formula solver", [("Equation", "v = v0 + a*t"), ("Solve for", "t")], "solve({0}, {1})"),
        None,
        ("Mechanics", [
            F("Projectile range", "", [], "trigsimp(2*v0^2*sin(theta)*cos(theta)/g)"),
            F("Projectile max height", "", [], "simplify((v0*sin(theta))^2/(2*g))"),
            F("Position under constant a", "", [], "integrate(integrate(a, t) + v0, t) + s0"),
            F("Work done by a spring", "", [], "integrate(k*x, (x, 0, d))"),
            F("Escape velocity", "", [], "solve(Eq(m*v^2/2, G*M*m/R), v)"),
            F("Gravitational potential", "", [], "integrate(G*M*m/r^2, (r, R, oo))"),
        ]),
        ("Oscillations", [
            F("Simple harmonic oscillator", "", [], "dsolve(x(t).diff(t, 2) + w^2*x(t), x(t))"),
            F("Damped oscillator", "", [], "dsolve(x(t).diff(t, 2) + 2*gamma*x(t).diff(t) + w^2*x(t), x(t))"),
            F("Pendulum (small angle)", "", [], "dsolve(theta(t).diff(t, 2) + g/L*theta(t), theta(t))"),
            F("Euler-Lagrange: oscillator", "", [], "euler_lagrange(m*x(t).diff(t)^2/2 - k*x(t)^2/2, x(t), t)"),
        ]),
        ("Electricity & thermo", [
            F("Coulomb: solve for r", "", [], "solve(Eq(F, k*q1*q2/r^2), r)"),
            F("Parallel resistors", "", [], "simplify(1/(1/R1 + 1/R2))"),
            F("RC discharge", "", [], "dsolve(Eq(R*q(t).diff(t) + q(t)/C, 0), q(t))"),
            F("Ideal gas: solve for T", "", [], "solve(Eq(P*V, n*R*T), T)"),
        ]),
        ("Relativity", [
            F("Lorentz factor series", "", [], "series(1/sqrt(1 - v^2/c^2), v, 0, 6)"),
            F("Relativistic energy series", "", [], "series(m*c^2/sqrt(1 - v^2/c^2), v, 0, 4)"),
        ]),
        ("Constants (SI)", [F(n, "", [], "const." + n) for n in
                            ("c", "G", "h", "hbar", "k_B", "e", "N_A", "R", "eps0", "mu0", "k_e", "m_e", "m_p", "m_n", "g", "sigma")]),
        F("Unit conversion: km/h → m/s", "", [], "units.convert_to(units.kilometer/units.hour, units.meter/units.second)"),
    ]),
]


def load_settings():
    cfg = dict(DEFAULTS)
    try:
        with open(CONFIG_FILE, "r", encoding="utf-8") as fh:
            cfg.update(json.load(fh))
    except Exception:
        pass
    return cfg


class Studio(Gtk.Window):
    def __init__(self):
        Gtk.Window.__init__(self, title=APP)
        self.cfg = load_settings()
        self.engine = eng.Engine()
        self.engine.digits = int(self.cfg["digits"])
        self.dark = bool(self.cfg["dark"])
        self.render_math = bool(self.cfg["math"]) and self.engine.mpl_ok
        self.font_pt = int(self.cfg["font"])
        self.log, self.history = [], []
        self.hist_pos, self.draft = 0, ""
        self.busy, self.cancel, self.worker, self.token = False, False, None, None
        self.last = None
        self.provider, self.pal, self.tags = None, LIGHT, {}
        w, h = int(self.cfg["w"]), int(self.cfg["h"])
        try:
            scr = Gdk.Screen.get_default()
            w, h = min(w, scr.get_width() - 30), min(h, scr.get_height() - 50)
        except Exception:
            pass
        self.set_default_size(w, h)
        self.set_position(Gtk.WindowPosition.CENTER)
        for icon in ("~/.local/share/icons/sympy-studio.png", "~/.local/share/icons/sympy-studio.svg"):
            try:
                self.set_icon_from_file(os.path.expanduser(icon))
                break
            except Exception:
                pass
        self._build()
        self._apply_theme()
        self.connect("delete-event", self._on_close)
        self.show_all()
        self.side_l.set_visible(bool(self.cfg["side_l"]))
        self.side_r.set_visible(bool(self.cfg["side_r"]))
        self._banner()
        self.iv.grab_focus()
        self._status("Ready - SymPy %s" % eng.sp.__version__ + ("" if self.engine.mpl_ok else
                     "   (matplotlib not found: plots and rendered math are off)"))
        if self.engine.mpl_ok:
            GLib.timeout_add(1500, self._preload)

    def _preload(self):
        threading.Thread(target=self.engine.preload_mpl, daemon=True).start()
        return False

    # ------------------------------------------------------------ UI construction
    def _build(self):
        self.accel = Gtk.AccelGroup()
        self.add_accel_group(self.accel)
        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        root.get_style_context().add_class("ss-root")
        self.add(root)
        root.pack_start(self._menubar(), False, False, 0)
        root.pack_start(self._toolbar(), False, False, 0)
        self.pan_l = Gtk.Paned(orientation=Gtk.Orientation.HORIZONTAL)
        root.pack_start(self.pan_l, True, True, 0)
        self.side_l = self._palette()
        self.pan_l.pack1(self.side_l, False, False)
        self.pan_l.set_position(262)
        self.pan_r = Gtk.Paned(orientation=Gtk.Orientation.HORIZONTAL)
        self.pan_l.pack2(self.pan_r, True, False)
        self.pan_r.pack1(self._worksheet(), True, False)
        self.side_r = self._rightpanel()
        self.pan_r.pack2(self.side_r, False, False)
        self.status = Gtk.Label()
        self.status.set_xalign(0)
        self.status.set_ellipsize(Pango.EllipsizeMode.END)
        self.status.get_style_context().add_class("ss-status")
        root.pack_start(self.status, False, False, 0)

    def _button(self, label, cb, css="ss-btn", tip=None):
        b = Gtk.Button(label=label)
        b.get_style_context().add_class(css)
        b.connect("clicked", lambda *_: cb())
        if tip:
            b.set_tooltip_text(tip)
        return b

    def _toolbar(self):
        bar = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        bar.get_style_context().add_class("ss-bar")
        bar.pack_start(self._button("▶  Evaluate", self.evaluate_input, "ss-run", "Shift+Enter or Ctrl+Enter"), False, False, 0)
        self.btn_stop = self._button("■  Stop", self.stop_run, "ss-stop", "Interrupt the running calculation (Ctrl+.)")
        self.btn_stop.set_sensitive(False)
        bar.pack_start(self.btn_stop, False, False, 0)
        bar.pack_start(self._button("Clear", self.clear_worksheet, tip="Clear the worksheet (Ctrl+L)"), False, False, 0)
        self.spinner = Gtk.Spinner()
        bar.pack_start(self.spinner, False, False, 4)
        self.tgl_dark = Gtk.ToggleButton(label="☾  Dark")
        self.tgl_dark.get_style_context().add_class("ss-btn")
        self.tgl_dark.set_active(self.dark)
        self.tgl_dark.connect("toggled", lambda w: self.set_dark(w.get_active()))
        bar.pack_end(self.tgl_dark, False, False, 0)
        self.spin_to = Gtk.SpinButton.new_with_range(0, 3600, 10)
        self.spin_to.set_value(int(self.cfg["timeout"]))
        self.spin_to.set_tooltip_text("Stop a calculation automatically after this many seconds (0 = never)")
        bar.pack_end(self.spin_to, False, False, 0)
        bar.pack_end(Gtk.Label(label="Timeout (s)"), False, False, 0)
        self.spin_dg = Gtk.SpinButton.new_with_range(5, 1000, 1)
        self.spin_dg.set_value(self.engine.digits)
        self.spin_dg.set_tooltip_text("Digits for numeric approximations")
        self.spin_dg.connect("value-changed", lambda w: setattr(self.engine, "digits", int(w.get_value())))
        bar.pack_end(self.spin_dg, False, False, 8)
        bar.pack_end(Gtk.Label(label="Digits"), False, False, 0)
        return bar

    def _palette(self):
        sc = Gtk.ScrolledWindow()
        sc.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        sc.set_min_content_width(240)
        sc.get_style_context().add_class("ss-side")
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        for m in ("top", "bottom", "start", "end"):
            getattr(box, "set_margin_" + m)(8)
        sc.add(box)
        for i, (title, items) in enumerate(PALETTE):
            exp = Gtk.Expander(label=title)
            exp.set_expanded(i == 0)
            inner = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=1)
            inner.set_margin_start(6)
            inner.set_margin_top(3)
            for label, snippet, mode in items:
                b = Gtk.Button(label=label)
                lbl = b.get_child()
                lbl.set_xalign(0.0)
                lbl.set_hexpand(True)
                b.get_style_context().add_class("ss-pal")
                b.set_tooltip_text(snippet)
                b.connect("clicked", lambda _w, s=snippet, md=mode: self.insert_snippet(s, md == "r"))
                inner.pack_start(b, False, False, 0)
            exp.add(inner)
            box.pack_start(exp, False, False, 0)
        exp = Gtk.Expander(label="Insert symbols")
        exp.set_expanded(True)
        grid = Gtk.Grid(column_spacing=3, row_spacing=3)
        grid.set_margin_top(4)
        for k, (shown, ins) in enumerate(SYMBOLS):
            b = Gtk.Button(label=shown)
            b.get_style_context().add_class("ss-pal")
            b.set_tooltip_text(ins)
            b.connect("clicked", lambda _w, s=ins: self.insert_snippet(s, False))
            grid.attach(b, k % 4, k // 4, 1, 1)
        exp.add(grid)
        box.pack_start(exp, False, False, 0)
        return sc

    def _worksheet(self):
        pan = Gtk.Paned(orientation=Gtk.Orientation.VERTICAL)
        sc = Gtk.ScrolledWindow()
        sc.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)
        self.ws = Gtk.TextView()
        self.ws.set_editable(False)
        self.ws.set_cursor_visible(False)
        self.ws.set_wrap_mode(Gtk.WrapMode.NONE)
        self.ws.set_left_margin(14)
        self.ws.set_right_margin(14)
        self.ws.set_top_margin(10)
        self.ws.set_bottom_margin(10)
        self.ws.set_pixels_above_lines(2)
        self.ws.set_pixels_below_lines(2)
        self.ws.get_style_context().add_class("ss-ws")
        self.wb = self.ws.get_buffer()
        T = self.wb.create_tag
        self.tags = {
            "li": T("li", weight=Pango.Weight.BOLD), "lo": T("lo", weight=Pango.Weight.BOLD),
            "in": T("in", weight=Pango.Weight.BOLD), "out": T("out"), "err": T("err", weight=Pango.Weight.BOLD),
            "approx": T("approx", style=Pango.Style.ITALIC), "muted": T("muted"),
            "title": T("title", weight=Pango.Weight.BOLD, scale=1.5)}
        self.end_mark = self.wb.create_mark("end", self.wb.get_end_iter(), False)
        sc.add(self.ws)
        pan.pack1(sc, True, False)
        inp = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        inp.set_size_request(-1, 135)
        hint = Gtk.Label(label="  Input  -  Shift+Enter evaluates  ·  Tab completes  ·  Ctrl+↑/↓ history  ·  type  help")
        hint.set_xalign(0)
        hint.get_style_context().add_class("ss-hint")
        inp.pack_start(hint, False, False, 2)
        isc = Gtk.ScrolledWindow()
        isc.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)
        self.iv = Gtk.TextView()
        self.iv.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
        self.iv.set_left_margin(12)
        self.iv.set_right_margin(12)
        self.iv.set_top_margin(8)
        self.iv.set_bottom_margin(8)
        self.iv.get_style_context().add_class("ss-in")
        self.iv.connect("key-press-event", self._on_key)
        self.ib = self.iv.get_buffer()
        isc.add(self.iv)
        inp.pack_start(isc, True, True, 0)
        pan.pack2(inp, False, False)
        return pan

    def _rightpanel(self):
        nb = Gtk.Notebook()
        nb.set_size_request(230, -1)
        nb.get_style_context().add_class("ss-side")
        # variables
        vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.var_store = Gtk.ListStore(str, str)
        self.var_tv = Gtk.TreeView(model=self.var_store)
        self.var_tv.get_style_context().add_class("ss-side")
        for i, title in enumerate(("Name", "Value")):
            r = Gtk.CellRendererText()
            r.set_property("ellipsize", Pango.EllipsizeMode.END)
            col = Gtk.TreeViewColumn(title, r, text=i)
            col.set_resizable(True)
            col.set_expand(i == 1)
            self.var_tv.append_column(col)
        self.var_tv.connect("row-activated", self._on_var_activated)
        sc = Gtk.ScrolledWindow()
        sc.add(self.var_tv)
        vbox.pack_start(sc, True, True, 0)
        vbox.pack_start(self._button("Remove selected", self._remove_var, tip="Same as kill(name)"), False, False, 2)
        nb.append_page(vbox, Gtk.Label(label="Variables"))
        # history
        self.hist_store = Gtk.ListStore(str)
        self.hist_tv = Gtk.TreeView(model=self.hist_store)
        self.hist_tv.get_style_context().add_class("ss-side")
        r = Gtk.CellRendererText()
        r.set_property("ellipsize", Pango.EllipsizeMode.END)
        self.hist_tv.append_column(Gtk.TreeViewColumn("Double-click to reuse", r, text=0))
        self.hist_tv.connect("row-activated", self._on_hist_activated)
        hs = Gtk.ScrolledWindow()
        hs.add(self.hist_tv)
        nb.append_page(hs, Gtk.Label(label="History"))
        return nb

    # ------------------------------------------------------------ menus
    def _add_items(self, menu, items):
        for it in items:
            if it is None:
                menu.append(Gtk.SeparatorMenuItem())
                continue
            label, act = it[0], it[1]
            if isinstance(act, list):
                mi = Gtk.MenuItem.new_with_mnemonic(label)
                sub = Gtk.Menu()
                mi.set_submenu(sub)
                self._add_items(sub, act)
            elif len(it) == 4 and isinstance(it[2], list):          # calculation entry
                mi = Gtk.MenuItem.new_with_mnemonic(label)
                mi.connect("activate", lambda _w, e=it: self._calc(e))
            else:                                                   # (label, callback, accel)
                mi = Gtk.MenuItem.new_with_mnemonic(label)
                mi.connect("activate", lambda _w, cb=act: cb())
                for acc in (it[2].split("|") if len(it) > 2 and it[2] else []):
                    key, mods = Gtk.accelerator_parse(acc)
                    mi.add_accelerator("activate", self.accel, key, mods, Gtk.AccelFlags.VISIBLE)
            menu.append(mi)

    def _check(self, menu, label, active, cb):
        mi = Gtk.CheckMenuItem.new_with_mnemonic(label)
        mi.set_active(active)
        mi.connect("toggled", lambda w: cb(w.get_active()))
        menu.append(mi)
        return mi

    def _menubar(self):
        bar = Gtk.MenuBar()

        def top(title, items=None):
            mi = Gtk.MenuItem.new_with_mnemonic(title)
            m = Gtk.Menu()
            mi.set_submenu(m)
            if items:
                self._add_items(m, items)
            bar.append(mi)
            return m

        top("_File", [
            ("_New session", self.new_session, "<Control>n"),
            ("_Open session…", self.open_session, "<Control>o"),
            ("_Save session…", self.save_session, "<Control>s"),
            None,
            ("Export worksheet as _text…", self.export_text),
            ("Export worksheet as _LaTeX…", self.export_tex),
            None,
            ("_Quit", self.close, "<Control>q")])
        top("_Edit", [
            ("_Evaluate", self.evaluate_input, "<Control>Return"),
            ("_Stop calculation", self.stop_run, "<Control>period"),
            None,
            ("Copy last result (_text)", lambda: self.copy_last(False), "<Control><Shift>c"),
            ("Copy last result (_LaTeX)", lambda: self.copy_last(True)),
            None,
            ("C_lear worksheet", self.clear_worksheet, "<Control>l"),
            ("Clear _input", lambda: self.ib.set_text(""))])
        for title, entries in MENUS:
            top(title, entries)
        v = top("_View")
        self.chk_dark = self._check(v, "_Dark theme", self.dark, self.set_dark)
        self.chk_math = self._check(v, "_Rendered math (needs matplotlib)", self.render_math, self.set_math)
        self.chk_math.set_sensitive(self.engine.mpl_ok)
        self._check(v, "Show _palette", bool(self.cfg["side_l"]), lambda a: self.side_l.set_visible(a))
        self._check(v, "Show _variables / history", bool(self.cfg["side_r"]), lambda a: self.side_r.set_visible(a))
        v.append(Gtk.SeparatorMenuItem())
        self._add_items(v, [
            ("Larger font", lambda: self.change_font(1), "<Control>plus|<Control>equal"),
            ("Smaller font", lambda: self.change_font(-1), "<Control>minus"),
            ("Reset font", lambda: self.change_font(0), "<Control>0")])
        top("_Help", [
            ("_Quick guide", self.show_guide, "F1"),
            ("_About", self.show_about)])
        return bar

    # ------------------------------------------------------------ theme / fonts
    def _apply_theme(self):
        self.pal = DARK if self.dark else LIGHT
        try:
            Gtk.Settings.get_default().set_property("gtk-application-prefer-dark-theme", self.dark)
        except Exception:
            pass
        prov = Gtk.CssProvider()
        try:
            prov.load_from_data(make_css(self.pal, self.font_pt).encode("utf-8"))
            screen = Gdk.Screen.get_default()
            if self.provider is not None:
                Gtk.StyleContext.remove_provider_for_screen(screen, self.provider)
            Gtk.StyleContext.add_provider_for_screen(screen, prov, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
            self.provider = prov
        except Exception as exc:
            print("CSS warning:", exc)
        for name, key in (("li", "lab_i"), ("lo", "lab_o"), ("in", "inp"), ("out", "out"), ("err", "err"),
                          ("approx", "muted"), ("muted", "muted"), ("title", "accent")):
            self.tags[name].set_property("foreground", self.pal[key])
        self.engine.theme = "dark" if self.dark else "light"

    def set_dark(self, value):
        value = bool(value)
        if value == self.dark:
            return
        self.dark = value
        self.tgl_dark.set_active(value)
        self.chk_dark.set_active(value)
        self._apply_theme()
        self._replay()

    def set_math(self, value):
        value = bool(value) and self.engine.mpl_ok
        if value == self.render_math:
            return
        self.render_math = value
        self._replay()

    def change_font(self, delta):
        self.font_pt = 12 if delta == 0 else max(8, min(28, self.font_pt + delta))
        self._apply_theme()

    # ------------------------------------------------------------ worksheet writing
    def _w(self, text, *tags):
        it = self.wb.get_end_iter()
        if tags:
            self.wb.insert_with_tags_by_name(it, text, *tags)
        else:
            self.wb.insert(it, text)

    def _banner(self):
        self._w("SymPy Studio", "title")
        self._w("   symbolic mathematics & physics workbench\n", "muted")
        self._w("─" * 74 + "\n", "muted")
        self._w("Type below and press Shift+Enter.  Try:  2x + 3y  ·  solve(x^2 = 4, x)  ·  "
                "integrate(sin(x)^2, x)  ·  plot(sin(x), (x, 0, 2*pi))\n"
                "The palette (left) and the menus contain ready-made commands.  Type  help  for the quick guide.\n", "muted")

    def _write_input(self, n, stmt, suppress):
        self._w("\n(%%i%d) " % n, "li")
        self._w(stmt.strip().replace("\n", "\n      ") + ("  $" if suppress else "") + "\n", "in")

    def _pixbuf(self, path):
        try:
            return GdkPixbuf.Pixbuf.new_from_file(path)
        except Exception:
            return None

    def _write_output(self, res):
        for line in res.printed:
            self._w("      " + line + "\n", "out")
        if res.kind == "error":
            self._w("   ✖ " + res.text + "\n", "err")
            return
        if res.kind == "none":
            return
        if res.suppress:
            self._w("      (output hidden)\n", "muted")
            return
        if res.kind == "text":
            self._w(res.text.rstrip("\n") + "\n", "out")
            return
        self._w("(%%o%d) " % res.n, "lo")
        if res.kind == "plot":
            pb = self._pixbuf(res.plot)
            if pb is not None:
                self.wb.insert_pixbuf(self.wb.get_end_iter(), pb)
            self._w("\n")
            return
        pb = None
        if self.render_math:
            path = res.img.get("dark" if self.dark else "light")
            pb = self._pixbuf(path) if path else None
        if pb is not None:
            self.wb.insert_pixbuf(self.wb.get_end_iter(), pb)
            self._w("\n")
        elif "\n" in res.text:
            self._w("\n" + "\n".join("    " + ln for ln in res.text.split("\n")) + "\n", "out")
        else:
            self._w(res.text + "\n", "out")
        if res.approx:
            self._w("      " + res.approx + "\n", "approx")

    def _scroll_end(self):
        GLib.idle_add(self._do_scroll)

    def _do_scroll(self):
        self.wb.move_mark(self.end_mark, self.wb.get_end_iter())
        self.ws.scroll_to_mark(self.end_mark, 0.0, True, 0.0, 1.0)
        return False

    def _replay(self):
        self.wb.set_text("")
        self._banner()
        for res in self.log:
            self._write_input(res.n, res.stmt, res.suppress)
            self._write_output(res)
        self._scroll_end()

    def clear_worksheet(self):
        self.log = []
        self.last = None
        self._replay()

    def _status(self, text):
        self.status.set_text(text)

    # ------------------------------------------------------------ running code
    def _get_input(self):
        return self.ib.get_text(self.ib.get_start_iter(), self.ib.get_end_iter(), True)

    def evaluate_input(self):
        text = self._get_input().strip()
        if text and self.run_code(text):
            self.ib.set_text("")

    def run_code(self, text):
        if self.busy:
            self._status("Busy - wait for the running calculation or press Stop.")
            return False
        stmts = eng.split_statements(text)
        if not stmts:
            return False
        self._push_history(text)
        self.busy, self.cancel = True, False
        self.token = object()
        self.btn_stop.set_sensitive(True)
        self.spinner.start()
        self._status("Computing…")
        render = self.render_math and self.engine.mpl_ok
        self.worker = threading.Thread(target=self._worker, args=(stmts, render, self.token), daemon=True)
        self.worker.start()
        secs = int(self.spin_to.get_value())
        if secs > 0:
            GLib.timeout_add_seconds(secs, self._on_timeout, self.token)
        return True

    def _worker(self, stmts, render, token):
        try:
            for stmt, suppress in stmts:
                if self.cancel:
                    break
                n = self.engine.next_label()
                GLib.idle_add(self._ui_input, n, stmt, suppress)
                try:
                    res = self.engine.evaluate(stmt, n, render=render)
                except BaseException as exc:
                    res = eng.Result(n, stmt)
                    res.kind, res.text = "error", "%s: %s" % (type(exc).__name__, exc)
                res.suppress = suppress
                GLib.idle_add(self._ui_output, res)
                if res.kind == "error":
                    break
        except BaseException:
            pass
        finally:
            GLib.idle_add(self._ui_done, token)

    def _ui_input(self, n, stmt, suppress):
        self._write_input(n, stmt, suppress)
        self._scroll_end()
        return False

    def _ui_output(self, res):
        self.log.append(res)
        self._write_output(res)
        if res.kind in ("value", "assign", "funcdef", "text"):
            self.last = res
        self._scroll_end()
        self._refresh_vars()
        if res.kind == "error":
            self._status("Error - see worksheet.")
        else:
            self._status("Done in %.3f s" % res.elapsed)
        return False

    def _ui_done(self, token):
        self.busy = False
        self.btn_stop.set_sensitive(False)
        self.spinner.stop()
        self.iv.grab_focus()
        return False

    def stop_run(self):
        if not self.busy or self.worker is None or self.worker.ident is None:
            return
        self.cancel = True
        ctypes.pythonapi.PyThreadState_SetAsyncExc(ctypes.c_ulong(self.worker.ident), ctypes.py_object(KeyboardInterrupt))
        self._status("Stopping…")

    def _on_timeout(self, token):
        if self.busy and self.token is token:
            self.stop_run()
            self._status("Stopped: timeout reached (change it at the bottom).")
        return False

    # ------------------------------------------------------------ input box helpers
    def insert_snippet(self, text, replace=True):
        if replace:
            self.ib.set_text(text)
        else:
            self.ib.insert_at_cursor(text)
        self.iv.grab_focus()

    def _push_history(self, text):
        if not self.history or self.history[-1] != text:
            self.history.append(text)
            self.hist_store.append([text.replace("\n", " ⏎ ")])
        self.hist_pos, self.draft = len(self.history), ""

    def _hist_move(self, delta):
        if not self.history:
            return
        if self.hist_pos == len(self.history):
            self.draft = self._get_input()
        self.hist_pos = max(0, min(len(self.history), self.hist_pos + delta))
        self.ib.set_text(self.draft if self.hist_pos == len(self.history) else self.history[self.hist_pos])

    def _on_key(self, _w, ev):
        kv, st = ev.keyval, ev.state
        shift, ctrl = bool(st & Gdk.ModifierType.SHIFT_MASK), bool(st & Gdk.ModifierType.CONTROL_MASK)
        if kv in (Gdk.KEY_Return, Gdk.KEY_KP_Enter) and (shift or ctrl):
            self.evaluate_input()
            return True
        if kv == Gdk.KEY_Tab and not (shift or ctrl):
            self._complete()
            return True
        if ctrl and kv == Gdk.KEY_Up:
            self._hist_move(-1)
            return True
        if ctrl and kv == Gdk.KEY_Down:
            self._hist_move(1)
            return True
        return False

    def _complete(self):
        buf = self.ib
        end = buf.get_iter_at_mark(buf.get_insert())
        start = end.copy()
        while start.backward_char():
            c = start.get_char()
            if not (c.isalnum() or c == "_"):
                start.forward_char()
                break
        word = buf.get_text(start, end, False)
        if not word:
            buf.insert_at_cursor("    ")
            return
        cands = sorted(n for n in self.engine.names() if n.startswith(word) and n != word)
        if not cands:
            self._status("No completion for '%s'" % word)
            return
        common = os.path.commonprefix(cands)
        if len(common) > len(word):
            buf.delete(start, end)
            buf.insert_at_cursor(common)
        if len(cands) > 1:
            self._status("Completions: " + "  ".join(cands[:14]) + ("  …" if len(cands) > 14 else ""))

    # ------------------------------------------------------------ side panels
    def _refresh_vars(self):
        self.var_store.clear()
        for name, val in self.engine.user_vars.items():
            txt = " ".join(str(val).split())
            self.var_store.append([name, txt if len(txt) < 70 else txt[:67] + "…"])

    def _on_var_activated(self, _tv, path, _col):
        self.insert_snippet(self.var_store[path][0], False)

    def _remove_var(self):
        model, it = self.var_tv.get_selection().get_selected()
        if it is not None:
            self.run_code("kill(%s)" % model[it][0])

    def _on_hist_activated(self, _tv, path, _col):
        self.ib.set_text(self.history[path.get_indices()[0]])
        self.iv.grab_focus()

    # ------------------------------------------------------------ dialogs
    def _calc(self, entry):
        label, title, fields, tmpl = entry
        if title == "@matrix":
            return self._ask("Enter matrix", [("Name", "A"), ("Rows: separate rows with ;  and entries with ,", "1, 2; 3, 4")],
                             lambda nm, rows: "%s = Matrix([%s])" % (nm, ", ".join("[%s]" % r.strip() for r in rows.split(";") if r.strip())))
        if not fields:
            return self.run_code(tmpl)
        return self._ask(title, fields, tmpl)

    def _ask(self, title, fields, tmpl):
        dlg = Gtk.Dialog(title=title, transient_for=self, modal=True)
        dlg.add_button("Cancel", Gtk.ResponseType.CANCEL)
        ok = dlg.add_button("Evaluate", Gtk.ResponseType.OK)
        ok.get_style_context().add_class("ss-run")
        dlg.set_default_response(Gtk.ResponseType.OK)
        grid = Gtk.Grid(column_spacing=10, row_spacing=8)
        for m in ("top", "bottom", "start", "end"):
            getattr(grid, "set_margin_" + m)(14)
        entries = []
        for r, (lab, default) in enumerate(fields):
            lb = Gtk.Label(label=lab)
            lb.set_xalign(1.0)
            en = Gtk.Entry()
            en.set_text(default)
            en.set_width_chars(36)
            en.set_hexpand(True)
            en.set_activates_default(True)
            grid.attach(lb, 0, r, 1, 1)
            grid.attach(en, 1, r, 1, 1)
            entries.append(en)
        dlg.get_content_area().add(grid)
        dlg.show_all()
        if entries:
            entries[0].grab_focus()
        resp = dlg.run()
        vals = [e.get_text().strip() for e in entries]
        dlg.destroy()
        if resp == Gtk.ResponseType.OK:
            try:
                code = tmpl(*vals) if callable(tmpl) else tmpl.format(*vals)
            except Exception as exc:
                return self._status("Could not build the command: %s" % exc)
            self.run_code(code)

    def _file_dialog(self, title, save, name=""):
        act = Gtk.FileChooserAction.SAVE if save else Gtk.FileChooserAction.OPEN
        dlg = Gtk.FileChooserDialog(title=title, transient_for=self, action=act)
        dlg.add_buttons("Cancel", Gtk.ResponseType.CANCEL, "Save" if save else "Open", Gtk.ResponseType.OK)
        if save:
            dlg.set_do_overwrite_confirmation(True)
            dlg.set_current_name(name)
        dlg.set_current_folder(os.path.expanduser("~"))
        path = dlg.get_filename() if dlg.run() == Gtk.ResponseType.OK else None
        dlg.destroy()
        return path

    def _message(self, text):
        d = Gtk.MessageDialog(transient_for=self, modal=True, message_type=Gtk.MessageType.INFO,
                              buttons=Gtk.ButtonsType.OK, text=text)
        d.run()
        d.destroy()

    def show_about(self):
        d = Gtk.AboutDialog(transient_for=self, modal=True)
        d.set_program_name(APP)
        d.set_version(VERSION)
        d.set_comments("A computer algebra workbench for symbolic mathematics and physics.\n"
                       "Engine: SymPy %s  ·  Interface: GTK 3" % eng.sp.__version__)
        d.run()
        d.destroy()

    def show_guide(self):
        d = Gtk.Dialog(title="Quick guide", transient_for=self, modal=True)
        d.add_button("Close", Gtk.ResponseType.CLOSE)
        d.set_default_size(820, 620)
        tv = Gtk.TextView()
        tv.set_editable(False)
        tv.set_left_margin(12)
        tv.set_top_margin(10)
        tv.get_style_context().add_class("ss-ws")
        tv.get_buffer().set_text(eng.HELP_TEXT)
        sc = Gtk.ScrolledWindow()
        sc.add(tv)
        d.get_content_area().pack_start(sc, True, True, 0)
        d.show_all()
        d.run()
        d.destroy()

    # ------------------------------------------------------------ sessions / export / clipboard
    def new_session(self):
        if self.busy:
            return self._status("Stop the running calculation first.")
        self.engine.reset()
        self.engine.counter = 0
        self.history = []
        self.hist_store.clear()
        self.var_store.clear()
        self.clear_worksheet()
        self._status("New session.")

    def save_session(self):
        path = self._file_dialog("Save session", True, "session.ssw")
        if path:
            with open(path, "w", encoding="utf-8") as fh:
                json.dump({"app": APP, "inputs": [r.stmt for r in self.log]}, fh, indent=1, ensure_ascii=False)
            self._status("Saved " + path)

    def open_session(self):
        path = self._file_dialog("Open session", False)
        if not path:
            return
        try:
            with open(path, "r", encoding="utf-8") as fh:
                inputs = json.load(fh)["inputs"]
        except Exception as exc:
            return self._message("Could not read the session file:\n%s" % exc)
        self.run_code("\n".join(inputs))

    def export_text(self):
        path = self._file_dialog("Export worksheet", True, "worksheet.txt")
        if path:
            with open(path, "w", encoding="utf-8") as fh:
                for r in self.log:
                    fh.write("(%%i%d) %s\n" % (r.n, r.stmt))
                    if r.kind not in ("none", "plot"):
                        fh.write("(%%o%d) %s\n" % (r.n, r.text))
                    fh.write("\n")
            self._status("Exported " + path)

    def export_tex(self):
        path = self._file_dialog("Export LaTeX", True, "worksheet.tex")
        if not path:
            return
        parts = [r"\documentclass[11pt]{article}", r"\usepackage{amsmath,amssymb}",
                 r"\usepackage[margin=2cm]{geometry}", r"\begin{document}", r"\section*{SymPy Studio worksheet}"]
        for r in self.log:
            parts.append("\\begin{verbatim}\n(%%i%d) %s\n\\end{verbatim}" % (r.n, r.stmt))
            if r.kind in ("value", "assign", "funcdef") and r.latex and not r.suppress:
                parts.append("\\[ " + r.latex + " \\]")
        parts.append(r"\end{document}")
        with open(path, "w", encoding="utf-8") as fh:
            fh.write("\n\n".join(parts) + "\n")
        self._status("Exported " + path)

    def copy_last(self, latex):
        if self.last is None:
            return self._status("Nothing to copy yet.")
        text = self.last.latex if latex else self.last.text
        Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text(text or "", -1)
        self._status("Copied the last result as %s." % ("LaTeX" if latex else "text"))

    # ------------------------------------------------------------ shutdown
    def _on_close(self, *_a):
        try:
            w, h = self.get_size()
            cfg = dict(dark=self.dark, math=self.render_math, font=self.font_pt,
                       digits=int(self.spin_dg.get_value()), timeout=int(self.spin_to.get_value()),
                       side_l=self.side_l.get_visible(), side_r=self.side_r.get_visible(), w=w, h=h)
            os.makedirs(os.path.dirname(CONFIG_FILE), exist_ok=True)
            with open(CONFIG_FILE, "w", encoding="utf-8") as fh:
                json.dump(cfg, fh)
        except Exception:
            pass
        return False


def main():
    if "--check" in sys.argv:
        sys.exit(0)
    if Gdk.Screen.get_default() is None:
        sys.exit("No graphical display found.\nStart your desktop (termux-x11 / X server) first, then launch SymPy Studio again.")
    atexit.register(shutil.rmtree, eng.CACHE_DIR, True)
    win = Studio()
    win.connect("destroy", Gtk.main_quit)
    Gtk.main()


if __name__ == "__main__":
    main()
SS_EOF
cat > "$ICON" <<'SS_EOF'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" width="128" height="128" xmlns:c2pa="http://c2pa.org/manifest">
  <defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#5b8def"/><stop offset="1" stop-color="#7c3aed"/></linearGradient></defs>
  <rect x="6" y="6" width="116" height="116" rx="24" fill="url(#g)"/>
  <text x="64" y="86" font-size="76" font-family="DejaVu Serif, serif" font-weight="bold"
        text-anchor="middle" fill="#ffffff">&#8721;</text>
  <text x="64" y="112" font-size="16" font-family="DejaVu Sans, sans-serif" text-anchor="middle"
        fill="#e0e7ff">SymPy</text>
<metadata><c2pa:manifest>AAAWgmp1bWIAAAAeanVtZGMycGEAEQAQgAAAqgA4m3EDYzJwYQAAABZcanVtYgAAAEdqdW1kYzJtYQARABCAAACqADibcQN1cm46YzJwYTo4YWNlZGIxYS0xYjUyLTRmNmMtOTI4NC0wM2ZjYTJiODM1OTYAAAADl2p1bWIAAAApanVtZGMyYXMAEQAQgAAAqgA4m3EDYzJwYS5hc3NlcnRpb25zAAAAALxqdW1iAAAARGp1bWRjYm9yABEAEIAAAKoAOJtxE2MycGEuaW5ncmVkaWVudC52MwAAAAAYYzJzaG0yJaMlL6QDuH7GV8Iu+MAAAABwY2JvcqNpZGM6Zm9ybWF0bWltYWdlL3N2Zyt4bWxqaW5zdGFuY2VJRHgseG1wOmlpZDo3NWMzZjA4YS1hMjYwLTQwOTUtOGMwMC0xMDY1ZjE5N2MwZGFscmVsYXRpb25zaGlwaHBhcmVudE9mAAAB4mp1bWIAAABBanVtZGNib3IAEQAQgAAAqgA4m3ETYzJwYS5hY3Rpb25zLnYyAAAAABhjMnNo2XNPo1qb2dylklA44ZtWUAAAAZljYm9yomdhY3Rpb25zgqJmYWN0aW9ua2MycGEub3BlbmVkanBhcmFtZXRlcnOha2luZ3JlZGllbnRzgaJjdXJseC1zZWxmI2p1bWJmPWMycGEuYXNzZXJ0aW9ucy9jMnBhLmluZ3JlZGllbnQudjNkaGFzaFggd0J7jnQrbhil7Rc/RvfLkDxZhzt2hqmZoL1v3+r89cmkZmFjdGlvbngdY29tLmFudGhyb3BpYy5jbGF1ZGUucHJvdmlkZWRqcGFyYW1ldGVyc6F4H2NvbS5hbnRocm9waWMub3JpZ2luLWNvbmZpZGVuY2VndW5rbm93bmtkZXNjcmlwdGlvbnhmQ2xhdWRlIHByb3ZpZGVkIHRoaXMgZmlsZSBhdCB0aGUgcmVxdWVzdCBvZiBhIHVzZXIgYW5kIG1heSBoYXZlIGNyZWF0ZWQgb3IgbW9kaWZpZWQgdGhlIGZpbGUgY29udGVudHMubXNvZnR3YXJlQWdlbnShZG5hbWVmQ2xhdWRlcmFsbEFjdGlvbnNJbmNsdWRlZPUAAADIanVtYgAAAEBqdW1kY2JvcgARABCAAACqADibcRNjMnBhLmhhc2guZGF0YQAAAAAYYzJzaD6MosNp21mHRFW2qP9X3hUAAACAY2JvcqVjYWxnZnNoYTI1NmNwYWRMAAAAAAAAAAAAAAAAZGhhc2hYIEIdz971Zj1+MxPhNGBG47iM4gnPRz8AOgslv0TiYVhMZG5hbWVuanVtYmYgbWFuaWZlc3RqZXhjbHVzaW9uc4GiZXN0YXJ0GQKeZmxlbmd0aBkeBAAAAj5qdW1iAAAAJ2p1bWRjMmNsABEAEIAAAKoAOJtxA2MycGEuY2xhaW0udjIAAAACD2Nib3KlY2FsZ2ZzaGEyNTZpc2lnbmF0dXJleE1zZWxmI2p1bWJmPS9jMnBhL3VybjpjMnBhOjhhY2VkYjFhLTFiNTItNGY2Yy05Mjg0LTAzZmNhMmI4MzU5Ni9jMnBhLnNpZ25hdHVyZWppbnN0YW5jZUlEeCx4bXA6aWlkOjMyMmJjNTQ0LTU2ZTItNDlkZS1hOGU3LWI0Yjc1ZDE3MGE5MXJjcmVhdGVkX2Fzc2VydGlvbnODomN1cmx4LXNlbGYjanVtYmY9YzJwYS5hc3NlcnRpb25zL2MycGEuaW5ncmVkaWVudC52M2RoYXNoWCB3QnuOdCtuGKXtFz9G98uQPFmHO3aGqZmgvW/f6vz1yaJjdXJseCpzZWxmI2p1bWJmPWMycGEuYXNzZXJ0aW9ucy9jMnBhLmFjdGlvbnMudjJkaGFzaFggD9TsI2GTKwszzIGdPc/QfhT534acTVBPk+uUws6h4VeiY3VybHgpc2VsZiNqdW1iZj1jMnBhLmFzc2VydGlvbnMvYzJwYS5oYXNoLmRhdGFkaGFzaFggTpTvUYo32twPMIqeDIqZUW2JS/1D+ABQfl228yJBYMV0Y2xhaW1fZ2VuZXJhdG9yX2luZm+jZG5hbWVvQW50aHJvcGljIEZpbGVzZ3ZlcnNpb25lMS4wLjBrc3BlY1ZlcnNpb25lMi40LjAAABA4anVtYgAAAChqdW1kYzJjcwARABCAAACqADibcQNjMnBhLnNpZ25hdHVyZQAAABAIY2JvctKEWQISogEmGCFZAgowggIGMIIBjaADAgECAhRA5aAK7sI50L64g/oGQgU9Z1UTADAKBggqhkjOPQQDAzBJMRcwFQYDVQQKEw5BbnRocm9waWMsIFBCQzEuMCwGA1UEAxMlQW50aHJvcGljIENvbnRlbnQgQ3JlZGVudGlhbHMgUm9vdCBDQTAeFw0yNjA4MDcxODQzNTZaFw0yODA4MDYxOTQzNTZaMEQxFzAVBgNVBAoTDkFudGhyb3BpYywgUEJDMSkwJwYDVQQDEyBBbnRocm9waWMgQ2xhdWRlIENvbnRlbnQgU2lnbmluZzBZMBMGByqGSM49AgEGCCqGSM49AwEHA0IABJh6CmvLUBgFFNU0vUKlOVtE6djd17L5SuwX0LemFisBM3dkd/3cyjxFA3Qo5S46fX0/ihY0VZ7mfb9KF703t5OjWDBWMA4GA1UdDwEB/wQEAwIHgDAVBgNVHSUEDjAMBgorBgEEAYPoXgIBMAwGA1UdEwEB/wQCMAAwHwYDVR0jBBgwFoAUzlHiBIFOZFsj+OPEz5o+nMHXXMIwCgYIKoZIzj0EAwMDZwAwZAIwMXMdFJ4BetLLVY7ORuE9noqbbAZOZn/aArXyTwFAZfKrPzxF2vPoJNf1+UCdg1XGAjBwX1zd9WGqYkqmL5SFqw1QySjr1zJfpJM9+1rdDwSPLMOPOjKuiXjoU/pUUeG9RwmhY3BhZFkNngAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPZYQFia+S6lOGHWOKIB0GdQysQyPtXb00KrqzzF/Zn397G+/IvZm4ECDhB5xpSaN03u4iLFzWGlTiCHjH4GHasBoXc=</c2pa:manifest></metadata></svg>
SS_EOF
$PY -m py_compile "$APP"/*.py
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
