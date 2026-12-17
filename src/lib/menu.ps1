# Menu de contexto no tema do Windows (claro ou escuro), com cantos arredondados nativos no Windows 11.
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
if (-not ('UsageTray.MenuRenderer' -as [type])) {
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

function New-MenuRenderer {
    $c = { param($r, $g, $b) [System.Drawing.Color]::FromArgb($r, $g, $b) }
    if (Test-LightTheme) { return New-Object UsageTray.MenuRenderer((& $c 249 249 249), (& $c 26 26 26), (& $c 232 232 232), (& $c 222 222 222)) }
    return New-Object UsageTray.MenuRenderer((& $c 44 44 44), (& $c 240 240 240), (& $c 61 61 61), (& $c 70 70 70))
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
            if ($item -isnot [System.Windows.Forms.ToolStripMenuItem]) { continue }
            $item.Padding = New-Object System.Windows.Forms.Padding(6, 5, 12, 5)
            $item.add_MouseEnter({ param($sender, $e) Open-SubmenuOnHover $sender })
        }
        $dd.add_Opening({
            param($sender, $e)
            $renderer = New-MenuRenderer
            $renderer.NativeCorners = [UsageTray.Corners]::Round($sender.Handle)
            $sender.Renderer = $renderer
        })
    }
}

