# Robo de terminal em pixel art, com o prompt >_ no visor.
$drawMascot = & (Join-Path $PSScriptRoot 'mascot.ps1')
$sprites = @(
    , @('....XX....', '..XXXXXX..', '.XEXXXXXX.', '.XXEXXXXX.', '.XEXXEEEX.', '..XXXXXX..')
    , @('...XX...', '.XXXXXX.', 'XEXXXXXX', 'XXEXXXXX', 'XEXXEEEX', '.XXXXXX.')
)
$color = [System.Drawing.Color]::FromArgb(161, 166, 250)
{
    param($g, $size, $state)
    & $drawMascot $g $size $state $sprites $color
}.GetNewClosure()
