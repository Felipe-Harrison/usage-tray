# Menu de contexto no tema do Windows (claro ou escuro), com cantos arredondados nativos no Windows 11 e slider proprio.
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
if (-not ('UsageTray.RangeSlider' -as [type])) {
    Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace UsageTray {
    public class MenuColors : ProfessionalColorTable {
        private readonly Color back, line;
        public MenuColors(Color back, Color line) { this.back = back; this.line = line; UseSystemColors = false; }
        public override Color ToolStripDropDownBackground { get { return back; } }
        public override Color ImageMarginGradientBegin { get { return back; } }
        public override Color ImageMarginGradientMiddle { get { return back; } }
        public override Color ImageMarginGradientEnd { get { return back; } }
        public override Color MenuBorder { get { return line; } }
        public override Color SeparatorDark { get { return line; } }
        public override Color SeparatorLight { get { return back; } }
    }

    public class MenuRenderer : ToolStripProfessionalRenderer {
        private readonly Color fore, hover, line;
        public bool NativeCorners;

        public MenuRenderer(Color back, Color fore, Color hover, Color line) : base(new MenuColors(back, line)) {
            this.fore = fore; this.hover = hover; this.line = line;
            RoundedEdges = true;
        }

        protected override void OnRenderToolStripBorder(ToolStripRenderEventArgs e) {
            if (!NativeCorners) base.OnRenderToolStripBorder(e);
        }

        protected override void OnRenderMenuItemBackground(ToolStripItemRenderEventArgs e) {
            if (!e.Item.Selected || !e.Item.Enabled) return;
            Rectangle r = new Rectangle(4, 1, e.Item.Width - 8, e.Item.Height - 2);
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            using (GraphicsPath path = Round(r, 4))
            using (SolidBrush b = new SolidBrush(hover)) e.Graphics.FillPath(b, path);
        }

        protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e) {
            e.TextColor = e.Item.Enabled ? fore : Color.FromArgb(120, fore);
            base.OnRenderItemText(e);
        }

        protected override void OnRenderArrow(ToolStripArrowRenderEventArgs e) {
            e.ArrowColor = fore;
            base.OnRenderArrow(e);
        }

        protected override void OnRenderItemCheck(ToolStripItemImageRenderEventArgs e) {
            Rectangle r = e.ImageRectangle;
            float cx = r.Left + r.Width / 2f, cy = r.Top + r.Height / 2f;
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            using (Pen p = new Pen(fore, 1.6f)) {
                p.StartCap = LineCap.Round; p.EndCap = LineCap.Round; p.LineJoin = LineJoin.Round;
                e.Graphics.DrawLines(p, new PointF[] {
                    new PointF(cx - 4, cy), new PointF(cx - 1, cy + 3), new PointF(cx + 4, cy - 3)
                });
            }
        }

        protected override void OnRenderSeparator(ToolStripSeparatorRenderEventArgs e) {
            int y = e.Item.Height / 2;
            using (Pen p = new Pen(line)) e.Graphics.DrawLine(p, 10, y, e.Item.Width - 10, y);
        }

        private static GraphicsPath Round(Rectangle r, int radius) {
            int d = radius * 2;
            GraphicsPath path = new GraphicsPath();
            path.AddArc(r.Left, r.Top, d, d, 180, 90);
            path.AddArc(r.Right - d, r.Top, d, d, 270, 90);
            path.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            path.AddArc(r.Left, r.Bottom - d, d, d, 90, 90);
            path.CloseFigure();
            return path;
        }
    }

    // Slider de dois pontos (Low < High) numa trilha pintada em tres faixas, com passo fixo.
    public class RangeSlider : Control {
        private int low = 50, high = 75, drag, hover, active = 1;
        private Color fore = Color.Black;
        private readonly float scale;
        public Color LowColor = Color.Green, MidColor = Color.Orange, HighColor = Color.Red;
        public string LowLabel = "", HighLabel = "";
        public int Step = 5, Minimum = 5, Maximum = 95;
        public event EventHandler ValueChanged;

        public RangeSlider() {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw | ControlStyles.Selectable, true);
            using (Graphics g = Graphics.FromHwnd(IntPtr.Zero)) scale = g.DpiX / 96f;
            Size = new Size((int)(250 * scale), (int)(54 * scale));
        }

        public int Low { get { return low; } }
        public int High { get { return high; } }

        // Atualiza os valores sem disparar ValueChanged.
        public void SetValues(int l, int h) {
            low = Clamp(l, Minimum, Maximum - Step);
            high = Clamp(h, low + Step, Maximum);
            Invalidate();
        }

        public void SetTheme(Color back, Color fore) { BackColor = back; this.fore = fore; Invalidate(); }

        private float Pad { get { return 16 * scale; } }
        private float TrackY { get { return 16 * scale; } }
        private float X(int v) { return Pad + (Width - 2 * Pad) * v / 100f; }
        private int ValueAt(int x) { return (int)Math.Round((x - Pad) * 100f / (Width - 2 * Pad) / Step) * Step; }
        private static int Clamp(int v, int min, int max) { return Math.Max(min, Math.Min(max, v)); }

        private int Nearest(int x) {
            float dl = Math.Abs(x - X(low)), dh = Math.Abs(x - X(high));
            if (dl != dh) return dl < dh ? 1 : 2;
            return x < X(low) ? 1 : 2;
        }

        private void MoveThumb(int thumb, int value) {
            int l = low, h = high;
            if (thumb == 1) l = Clamp(value, Minimum, high - Step);
            else h = Clamp(value, low + Step, Maximum);
            if (l == low && h == high) return;
            low = l; high = h;
            Invalidate();
            if (ValueChanged != null) ValueChanged(this, EventArgs.Empty);
        }

        protected override void OnPaint(PaintEventArgs e) {
            Graphics g = e.Graphics;
            g.Clear(BackColor);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            float y = TrackY;
            DrawSegment(g, LowColor, X(0), X(low), y);
            DrawSegment(g, MidColor, X(low), X(high), y);
            DrawSegment(g, HighColor, X(high), X(100), y);
            DrawThumb(g, X(low), y, MidColor, drag == 1 || hover == 1 || (Focused && active == 1));
            DrawThumb(g, X(high), y, HighColor, drag == 2 || hover == 2 || (Focused && active == 2));

            int top = (int)(y + 12 * scale);
            Rectangle area = new Rectangle((int)(Pad - 6 * scale), top, (int)(Width - 2 * Pad + 12 * scale), Height - top);
            TextRenderer.DrawText(g, string.Format("{0} {1}%", LowLabel, low), Font, area, fore, TextFormatFlags.Left | TextFormatFlags.Top);
            TextRenderer.DrawText(g, string.Format("{0} {1}%", HighLabel, high), Font, area, fore, TextFormatFlags.Right | TextFormatFlags.Top);
        }

        private void DrawSegment(Graphics g, Color c, float x1, float x2, float y) {
            using (Pen p = new Pen(c, 4 * scale)) {
                p.StartCap = LineCap.Round; p.EndCap = LineCap.Round;
                g.DrawLine(p, x1, y, x2, y);
            }
        }

        private void DrawThumb(Graphics g, float x, float y, Color c, bool lit) {
            float r = 8 * scale, inner = (lit ? 5.5f : 4f) * scale;
            using (SolidBrush b = new SolidBrush(BackColor)) g.FillEllipse(b, x - r, y - r, 2 * r, 2 * r);
            using (Pen p = new Pen(Color.FromArgb(110, fore), scale)) g.DrawEllipse(p, x - r, y - r, 2 * r, 2 * r);
            using (SolidBrush b = new SolidBrush(c)) g.FillEllipse(b, x - inner, y - inner, 2 * inner, 2 * inner);
        }

        protected override void OnMouseDown(MouseEventArgs e) {
            base.OnMouseDown(e);
            if (e.Button != MouseButtons.Left) return;
            Focus();
            drag = active = Nearest(e.X);
            MoveThumb(drag, ValueAt(e.X));
            Invalidate();
        }

        protected override void OnMouseMove(MouseEventArgs e) {
            base.OnMouseMove(e);
            if (drag != 0) { MoveThumb(drag, ValueAt(e.X)); return; }
            int h = Math.Abs(e.Y - TrackY) <= 10 * scale ? Nearest(e.X) : 0;
            if (h != 0 && Math.Abs(e.X - X(h == 1 ? low : high)) > 10 * scale) h = 0;
            Cursor = h != 0 ? Cursors.Hand : Cursors.Default;
            if (h != hover) { hover = h; Invalidate(); }
        }

        protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); drag = 0; Invalidate(); }
        protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); hover = 0; Invalidate(); }
        protected override void OnGotFocus(EventArgs e) { base.OnGotFocus(e); Invalidate(); }
        protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); Invalidate(); }

        // Setas movem o ponto ativo; Tab alterna entre os dois pontos.
        protected override bool IsInputKey(Keys key) {
            Keys k = key & Keys.KeyCode;
            return k == Keys.Left || k == Keys.Right || k == Keys.Up || k == Keys.Down || k == Keys.Tab || base.IsInputKey(key);
        }

        protected override void OnKeyDown(KeyEventArgs e) {
            base.OnKeyDown(e);
            if (e.KeyCode == Keys.Tab) { active = active == 1 ? 2 : 1; Invalidate(); e.Handled = true; return; }
            int delta = (e.KeyCode == Keys.Right || e.KeyCode == Keys.Up) ? Step : (e.KeyCode == Keys.Left || e.KeyCode == Keys.Down) ? -Step : 0;
            if (delta == 0) return;
            MoveThumb(active, (active == 1 ? low : high) + delta);
            e.Handled = true;
        }
    }

    public static class Corners {
        [DllImport("dwmapi.dll")]
        private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attribute, ref int value, int size);

        // DWMWA_WINDOW_CORNER_PREFERENCE = DWMWCP_ROUNDSMALL; falha fora do Windows 11.
        public static bool Round(IntPtr hwnd) {
            int pref = 3;
            try { return DwmSetWindowAttribute(hwnd, 33, ref pref, 4) == 0; } catch { return false; }
        }
    }
}
'@
}

function Test-LightTheme {
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    try { return [int](Get-ItemPropertyValue $key -Name SystemUsesLightTheme) -eq 1 } catch { return $true }
}

function Get-MenuTheme {
    $c = { param($r, $g, $b) [System.Drawing.Color]::FromArgb($r, $g, $b) }
    if (Test-LightTheme) { return @{ Back = (& $c 249 249 249); Fore = (& $c 26 26 26); Hover = (& $c 232 232 232); Line = (& $c 222 222 222) } }
    return @{ Back = (& $c 44 44 44); Fore = (& $c 240 240 240); Hover = (& $c 61 61 61); Line = (& $c 70 70 70) }
}

# Menu aberto pela bandeja nao expande submenu no hover; o item sob o mouse abre o seu e fecha os irmaos.
function Open-SubmenuOnHover([System.Windows.Forms.ToolStripMenuItem]$item) {
    foreach ($sibling in $item.Owner.Items) {
        if ($sibling -is [System.Windows.Forms.ToolStripMenuItem] -and $sibling -ne $item -and $sibling.DropDown.Visible) { $sibling.HideDropDown() }
    }
    if ($item.HasDropDownItems -and -not $item.DropDown.Visible) { $item.ShowDropDown() }
}

function Get-DropDowns([System.Windows.Forms.ToolStripDropDown]$dropDown) {
    $dropDown
    foreach ($item in $dropDown.Items) {
        if ($item -is [System.Windows.Forms.ToolStripMenuItem] -and $item.HasDropDownItems) { Get-DropDowns $item.DropDown }
    }
}

# Aplica tema, fonte e cantos ao menu e aos submenus em qualquer nivel; o tema e relido a cada abertura.
function Set-ModernMenu([System.Windows.Forms.ContextMenuStrip]$menu) {
    $font = New-Object System.Drawing.Font('Segoe UI', 9.5)
    $dropDowns = @(Get-DropDowns $menu)
    foreach ($dd in $dropDowns) {
        $dd.Font = $font
        $dd.Padding = New-Object System.Windows.Forms.Padding(0, 4, 0, 4)
        $dd.ShowImageMargin = $false
        $dd.ShowCheckMargin = ($dd -ne $menu)
        foreach ($item in $dd.Items) {
            if ($item -is [System.Windows.Forms.ToolStripControlHost]) { $item.Control.Font = $font }
            if ($item -isnot [System.Windows.Forms.ToolStripMenuItem]) { continue }
            $item.Padding = New-Object System.Windows.Forms.Padding(6, 5, 12, 5)
            $item.add_MouseEnter({ param($sender, $e) Open-SubmenuOnHover $sender })
        }
        $dd.add_Opening({
            param($sender, $e)
            $theme = Get-MenuTheme
            $renderer = New-Object UsageTray.MenuRenderer($theme.Back, $theme.Fore, $theme.Hover, $theme.Line)
            $renderer.NativeCorners = [UsageTray.Corners]::Round($sender.Handle)
            $sender.Renderer = $renderer
            foreach ($item in $sender.Items) {
                if ($item -is [System.Windows.Forms.ToolStripControlHost] -and $item.Control -is [UsageTray.RangeSlider]) { $item.Control.SetTheme($theme.Back, $theme.Fore) }
            }
        })
    }
}

