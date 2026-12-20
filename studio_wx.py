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
