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
