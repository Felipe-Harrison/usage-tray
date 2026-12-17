# Percentual da janela de 5h em branco sobre quadrado na cor do limite, em coordenadas 32.
{
    param($g, $size, $state)
    $g.ScaleTransform($size / 32, $size / 32)
    $back = New-Object System.Drawing.SolidBrush $state.Color
    $g.FillRectangle($back, 0, 0, 32, 32)
    $g.SmoothingMode = 'AntiAlias'
    $g.TextRenderingHint = 'AntiAliasGridFit'
    $px = if ($state.Text.Length -ge 3) { 13 } else { 19 }
    $font = New-Object System.Drawing.Font('Segoe UI', $px, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $fmt = New-Object System.Drawing.StringFormat
    $fmt.Alignment = 'Center'
    $fmt.LineAlignment = 'Center'
    $g.DrawString($state.Text, $font, [System.Drawing.Brushes]::White, [System.Drawing.RectangleF]::new(0, 1, 32, 32), $fmt)
    $back.Dispose(); $font.Dispose(); $fmt.Dispose()
}
