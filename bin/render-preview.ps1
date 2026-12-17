# Gera docs/img/estados.png: cada visual de platforms\windows\visuals em cada estado de uso.
param(
    [string]$Out = (Join-Path (Split-Path $PSScriptRoot -Parent) 'docs\img\estados.png'),
    [int]$Size = 24,
    [int]$Zoom = 4
)
$root = Split-Path $PSScriptRoot -Parent
$windows = Join-Path $root 'platforms\windows'
. (Join-Path $windows 'lib\icon.ps1')
$cfg = Get-Content (Join-Path $windows 'config.default.json') -Raw | ConvertFrom-Json
$visuals = Get-Visuals (Join-Path $windows 'visuals')
$e = [char]0xEA

$states = @(
    @{ Title = 'sem dados'; Sub = 'janela renovada ou sem cache'; State = (New-UsageState $null $null $cfg) },
    @{ Title = 'verde'; Sub = "at$e $($cfg.amarelo_acima_de)%"; State = (New-UsageState 28 40 $cfg) },
    @{ Title = 'amarelo'; Sub = "$($cfg.amarelo_acima_de)% a $($cfg.vermelho_acima_de)%"; State = (New-UsageState 70 60 $cfg) },
    @{ Title = 'vermelho'; Sub = "acima de $($cfg.vermelho_acima_de)%"; State = (New-UsageState 91 80 $cfg) }
)
$names = @($visuals.Keys)

$pad = 32; $labelW = 130; $cellW = 170; $cellH = 150; $headH = 64; $titleH = 56; $footH = 40
$width = $pad * 2 + $labelW + $cellW * $states.Count
$height = $pad * 2 + $titleH + $headH + $cellH * $names.Count + $footH
$canvas = New-Object System.Drawing.Bitmap $width, $height
$g = [System.Drawing.Graphics]::FromImage($canvas)
$g.SmoothingMode = 'AntiAlias'
$g.TextRenderingHint = 'AntiAliasGridFit'
$g.Clear([System.Drawing.Color]::FromArgb(24, 24, 24))

$fTitle = New-Object System.Drawing.Font('Segoe UI Semibold', 18)
$fHead = New-Object System.Drawing.Font('Segoe UI Semibold', 11)
$fSub = New-Object System.Drawing.Font('Segoe UI', 9)
$fLabel = New-Object System.Drawing.Font('Consolas', 12, [System.Drawing.FontStyle]::Bold)
$white = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(235, 235, 235))
$muted = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(150, 150, 150))
$tile = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(40, 40, 40))
$center = New-Object System.Drawing.StringFormat
$center.Alignment = 'Center'

$g.DrawString("usage-tray: estados do $([char]0xED)cone", $fTitle, $white, $pad, $pad)
$g.DrawString("cor pela janela de 5h  |  $($Size) px ampliado $($Zoom)x", $fSub, $muted, $pad + 2, $pad + 34)

$y0 = $pad + $titleH
for ($c = 0; $c -lt $states.Count; $c++) {
    $x = $pad + $labelW + $c * $cellW
    $g.DrawString($states[$c].Title, $fHead, $white, [System.Drawing.RectangleF]::new($x, $y0 + 8, $cellW, 22), $center)
    $g.DrawString($states[$c].Sub, $fSub, $muted, [System.Drawing.RectangleF]::new($x, $y0 + 30, $cellW, 20), $center)
}

$box = $Size * $Zoom
for ($r = 0; $r -lt $names.Count; $r++) {
    $y = $y0 + $headH + $r * $cellH
    $g.DrawString($names[$r], $fLabel, $white, $pad, $y + $cellH / 2 - 18)
    if ($names[$r] -eq $cfg.visual) { $g.DrawString('padr' + [char]0xE3 + 'o', $fSub, $muted, $pad + 1, $y + $cellH / 2 + 2) }
    for ($c = 0; $c -lt $states.Count; $c++) {
        $x = $pad + $labelW + $c * $cellW
        $tx = $x + ($cellW - $box - 24) / 2; $ty = $y + ($cellH - $box - 24) / 2
        $g.FillRectangle($tile, $tx, $ty, $box + 24, $box + 24)
        $icon = New-TrayIcon $visuals[$names[$r]] $Size $states[$c].State
        $bmp = $icon.Icon.ToBitmap()
        $g.InterpolationMode = 'NearestNeighbor'
        $g.PixelOffsetMode = 'Half'
        $g.DrawImage($bmp, [int]($tx + 12), [int]($ty + 12), $box, $box)
        $g.InterpolationMode = 'HighQualityBicubic'
        $g.PixelOffsetMode = 'Default'
        $bmp.Dispose(); Remove-TrayIcon $icon
    }
}

$g.DrawString("limites, aviso e visual ajust" + [char]0xE1 + "veis no menu Configura" + [char]0xE7 + [char]0xF5 + "es", $fSub, $muted, $pad + 2, $height - $pad - 14)

New-Item -ItemType Directory -Force (Split-Path $Out -Parent) | Out-Null
$canvas.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $canvas.Dispose()
Write-Output $Out
