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
