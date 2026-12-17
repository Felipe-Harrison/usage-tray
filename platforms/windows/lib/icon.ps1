# Carrega os visuais da pasta visuals e transforma o desenho de um deles em icone da bandeja.
Add-Type -AssemblyName System.Drawing
if (-not ('UsageTray.IconApi' -as [type])) {
    Add-Type -Namespace UsageTray -Name IconApi -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool DestroyIcon(System.IntPtr h);
'@
}

# Cada .ps1 da pasta devolve um scriptblock param($g, $size, $state); o nome do arquivo e o nome do visual.
function Get-Visuals([string]$dir) {
    $visuals = [ordered]@{}
    foreach ($file in Get-ChildItem $dir -Filter *.ps1 | Sort-Object Name) {
        try { $draw = & $file.FullName } catch { Write-Warning "Visual $($file.Name): $_"; continue }
        if ($draw -is [scriptblock]) { $visuals[$file.BaseName] = $draw }
        else { Write-Warning "Visual $($file.Name) nao devolveu um scriptblock." }
    }
    return $visuals
}

function Get-UsageColors {
    return @{
        Green  = [System.Drawing.Color]::FromArgb(39, 150, 80)
        Yellow = [System.Drawing.Color]::FromArgb(230, 160, 0)
        Red    = [System.Drawing.Color]::FromArgb(214, 48, 49)
    }
}

function Get-UsageColor([double]$pct, $cfg) {
    $colors = Get-UsageColors
    if ($pct -gt $cfg.vermelho_acima_de) { return $colors.Red }
    if ($pct -gt $cfg.amarelo_acima_de) { return $colors.Yellow }
    return $colors.Green
}

# Estado entregue aos visuais; sem dados, a cor e cinza e o texto e '--'.
function New-UsageState($pct, $weekPct, $cfg) {
    if ($null -eq $pct) {
        return @{ HasData = $false; Pct = 0.0; WeekPct = $weekPct; Text = '--'; Color = [System.Drawing.Color]::Gray }
    }
    return @{ HasData = $true; Pct = [double]$pct; WeekPct = $weekPct; Text = [string][math]::Round($pct); Color = (Get-UsageColor $pct $cfg) }
}

# Devolve @{ Icon; Handle }; o Handle vai para Remove-TrayIcon quando o icone sai de uso.
function New-TrayIcon([scriptblock]$draw, [int]$size, [hashtable]$state) {
    $bmp = New-Object System.Drawing.Bitmap $size, $size
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try { & $draw $g $size $state } finally { $g.Dispose() }
    $hIcon = $bmp.GetHicon()
    $bmp.Dispose()
    return @{ Icon = [System.Drawing.Icon]::FromHandle($hIcon); Handle = $hIcon }
}

function Remove-TrayIcon($icon) {
    if (-not $icon) { return }
    $icon.Icon.Dispose()
    [UsageTray.IconApi]::DestroyIcon($icon.Handle) | Out-Null
}
