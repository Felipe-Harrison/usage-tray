# Faisca no centro e anel de progresso da janela de 5h, desenhados em coordenadas 32.
{
    param($g, $size, $state)
    $g.ScaleTransform($size / 32, $size / 32)
    $g.SmoothingMode = 'AntiAlias'
    $track = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(90, 128, 128, 128), 4)
    $g.DrawEllipse($track, 2, 2, 28, 28)
    if ($state.Pct -gt 0) {
        $arc = New-Object System.Drawing.Pen($state.Color, 4)
        $g.DrawArc($arc, 2, 2, 28, 28, -90, [float](360 * [math]::Min($state.Pct, 100) / 100))
        $arc.Dispose()
    }
    $spark = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(217, 119, 87), 2.6)
    $spark.StartCap = 'Round'; $spark.EndCap = 'Round'
    for ($i = 0; $i -lt 8; $i++) {
        $ang = $i * [math]::PI / 4
        $len = if ($i % 2 -eq 0) { 8.5 } else { 6 }
        $g.DrawLine($spark, [float]16, [float]16, [float](16 + $len * [math]::Cos($ang)), [float](16 + $len * [math]::Sin($ang)))
    }
    $track.Dispose(); $spark.Dispose()
}
