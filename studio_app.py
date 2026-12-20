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
