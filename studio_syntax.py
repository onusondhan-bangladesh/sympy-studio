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
