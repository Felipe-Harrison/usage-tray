# Mascote em pixel art com a barra de uso da janela de 5h na base.
# X e corpo, E e olho, . e vazio; a celula tem lado inteiro em px para nao borrar.
{
    param($g, $size, $state)
    $rows = @(
        '.XXXXXXXX.',
        '.XEXXXXEX.',
        '.XEXXXXEX.',
        'XXXXXXXXXX',
        '.XXXXXXXX.',
        '.X.X..X.X.'
    )
    $body = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(217, 119, 87))
    $eye = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(30, 30, 30))
    $track = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(110, 128, 128, 128))
    $fill = New-Object System.Drawing.SolidBrush $state.Color

    $cols = $rows[0].Length
    $cell = [math]::Max(1, [math]::Floor($size / $cols))
    $barH = [math]::Max(2, [math]::Round($size / 5))
    $left = [math]::Floor(($size - $cols * $cell) / 2)
    $top = [math]::Max(0, [math]::Floor(($size - $barH - 1 - $rows.Count * $cell) / 2))
    for ($r = 0; $r -lt $rows.Count; $r++) {
        for ($c = 0; $c -lt $cols; $c++) {
            $brush = switch ($rows[$r][$c]) { 'X' { $body } 'E' { $eye } default { $null } }
            if ($brush) { $g.FillRectangle($brush, $left + $c * $cell, $top + $r * $cell, $cell, $cell) }
        }
    }

    $g.FillRectangle($track, 0, $size - $barH, $size, $barH)
    $w = [int][math]::Round($size * [math]::Min($state.Pct, 100) / 100)
    if ($w -gt 0) { $g.FillRectangle($fill, 0, $size - $barH, $w, $barH) }
    $body.Dispose(); $eye.Dispose(); $track.Dispose(); $fill.Dispose()
}
