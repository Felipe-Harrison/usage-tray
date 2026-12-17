# Icone de bandeja com o uso do Claude Code, lido do cache gravado pelo status line.
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -Namespace Win32 -Name Native -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern uint GetDpiForSystem();
[DllImport("user32.dll")] public static extern int GetSystemMetricsForDpi(int index, uint dpi);
'@
[Win32.Native]::SetProcessDPIAware() | Out-Null
# Lado do icone da bandeja em px, definido pela escala da tela (16 em 100%, 20 em 125%, 24 em 150%).
$IconSize = [Win32.Native]::GetSystemMetricsForDpi(49, [Win32.Native]::GetDpiForSystem())
if ($IconSize -lt 16) { $IconSize = 16 }

$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'UsageTray', [ref]$created)
if (-not $created) { exit }

. (Join-Path $PSScriptRoot 'lib\icon.ps1')
. (Join-Path $PSScriptRoot 'lib\menu.ps1')
. (Join-Path $PSScriptRoot 'lib\usage.ps1')

$root = Split-Path $PSScriptRoot -Parent
$provider = 'claude'
$stateDir = Get-UsageStateDir
$configPath = Join-Path $stateDir 'config.json'
$defaultsPath = Join-Path $root 'config\tray.default.json'
$a = [char]0xE1

function Read-JsonFile([string]$path) {
    if (-not (Test-Path $path)) { return $null }
    try { return Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json } catch { return $null }
}

# O config.json do usuario sobrepoe, chave a chave, o config\tray.default.json do pacote.
function Read-Config {
    $cfg = @{}
    foreach ($file in (Read-JsonFile $defaultsPath), (Read-JsonFile $configPath)) {
        if ($file) { foreach ($p in $file.PSObject.Properties) { $cfg[$p.Name] = $p.Value } }
    }
    return $cfg
}

# Grava no config.json do usuario as chaves do hashtable, preservando as demais.
function Save-Config([hashtable]$values) {
    New-Item -ItemType Directory -Force $stateDir | Out-Null
    $file = Read-JsonFile $configPath
    if (-not $file) { $file = [pscustomobject]@{} }
    foreach ($k in $values.Keys) { $file | Add-Member -NotePropertyName $k -NotePropertyValue $values[$k] -Force }
    [IO.File]::WriteAllText($configPath, ($file | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
}

function Test-ConfigMatch([hashtable]$values) {
    foreach ($k in $values.Keys) {
        if ((@($script:cfg[$k]) -join ',') -ne (@($values[$k]) -join ',')) { return $false }
    }
    return $true
}

$startupLink = Join-Path ([Environment]::GetFolderPath('Startup')) 'Usage Tray.lnk'

function Set-StartWithWindows([bool]$enabled) {
    if (-not $enabled) { Remove-Item $startupLink -ErrorAction SilentlyContinue; return }
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($startupLink)
    $shortcut.TargetPath = 'wscript.exe'
    $shortcut.Arguments = "`"$(Join-Path $root 'bin\start-tray.vbs')`""
    $shortcut.Save()
}

# Sem config.json, o arquivo nasce com os padroes para servir de modelo.
function Open-ConfigFile {
    New-Item -ItemType Directory -Force $stateDir | Out-Null
    if (-not (Test-Path $configPath)) { Copy-Item $defaultsPath $configPath }
    Start-Process notepad.exe "`"$configPath`""
}

function Format-Age([int]$seconds) {
    if ($seconds -lt 90) { return 'agora' }
    if ($seconds -lt 3600) { return "h$a $([math]::Round($seconds / 60))min" }
    return "h$a $([math]::Round($seconds / 3600, 1))h"
}

# Rotulo curto da janela pela duracao: 'Sem' para 7 dias, dias inteiros em 'd', o resto em horas.
function Format-WindowLabel([long]$seconds) {
    if ($seconds -eq 7 * 86400) { return 'Sem' }
    if ($seconds -ge 86400 -and $seconds % 86400 -eq 0) { return "$($seconds / 86400)d" }
    return "$([math]::Round($seconds / 3600))h"
}

function Format-Reset([long]$epoch, [bool]$withDay) {
    $dt = [DateTimeOffset]::FromUnixTimeSeconds($epoch).LocalDateTime
    if ($withDay) { return $dt.ToString('dd/MM HH:mm') }
    return $dt.ToString('HH:mm')
}

$visuals = Get-Visuals (Join-Path $PSScriptRoot 'visuals')
$notify = New-Object System.Windows.Forms.NotifyIcon
$notify.Visible = $true
$script:current = $null
$script:details = 'Sem dados ainda.'
$script:alerted = @{}
$script:cfg = Read-Config
$timer = New-Object System.Windows.Forms.Timer

# Visual desconhecido ou que falha ao desenhar cai no primeiro visual que funcionar.
function Set-TrayIcon([hashtable]$state) {
    $names = @($script:cfg.visual) + @($visuals.Keys) | Where-Object { $visuals.Contains($_) } | Select-Object -Unique
    foreach ($name in $names) {
        try { $new = New-TrayIcon $visuals[$name] $IconSize $state; break }
        catch { Write-Warning "Visual ${name}: $_" }
    }
    if (-not $new) { return }
    $notify.Icon = $new.Icon
    Remove-TrayIcon $script:current
    $script:current = $new
}

function Update-Tray {
    $script:cfg = Read-Config
    $ms = 1000 * [int]$script:cfg.intervalo_segundos
    if ($ms -ge 1000 -and $timer.Interval -ne $ms) { $timer.Interval = $ms }
    $usage = Read-UsageCache $provider
    if (-not $usage) {
        Set-TrayIcon (New-UsageState $null $null $script:cfg)
        $notify.Text = 'Claude: sem dados (abra uma sess' + [char]0xE3 + 'o)'
        $script:details = 'Sem dados ainda.'
        return
    }
    # A primeira janela e a principal: define a cor e os avisos; a segunda entra no visual e no texto.
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $age = Format-Age ($now - $usage.UpdatedAt)
    $windows = $usage.Windows
    $primary = $windows[0]
    $secondary = if ($windows.Count -gt 1) { $windows[1] } else { $null }
    $primaryLabel = Format-WindowLabel $primary.WindowSeconds
    $primaryLive = $now -lt $primary.ResetsAt
    $secondaryLive = $secondary -and $now -lt $secondary.ResetsAt
    $secondaryPct = if ($secondaryLive) { $secondary.UsedPercentage } else { $null }

    if (-not $primaryLive) {
        Set-TrayIcon (New-UsageState $null $secondaryPct $script:cfg)
        $lines = @("${primaryLabel}: janela renovada")
    } else {
        $pct = $primary.UsedPercentage
        $reset = Format-Reset $primary.ResetsAt ($primary.WindowSeconds -gt 86400)
        Set-TrayIcon (New-UsageState $pct $secondaryPct $script:cfg)
        $lines = @("${primaryLabel}: $([math]::Round($pct))% reset $reset")
        foreach ($limit in @($script:cfg.aviso_acima_de)) {
            $key = "$($primary.ResetsAt)-$limit"
            if ($pct -ge $limit -and -not $script:alerted[$key]) {
                $script:alerted[$key] = $true
                $notify.ShowBalloonTip(5000, 'Claude Code', "Janela de $primaryLabel em $([math]::Round($pct))%. Reset $reset.", 'Warning')
            }
        }
    }

    if ($secondary) {
        $secondaryLabel = Format-WindowLabel $secondary.WindowSeconds
        if (-not $secondaryLive) { $lines += "${secondaryLabel}: renovada" }
        else { $lines += "${secondaryLabel}: $([math]::Round($secondaryPct))% reset $(Format-Reset $secondary.ResetsAt ($secondary.WindowSeconds -gt 86400))" }
    }

    $text = $lines -join "`n"
    $script:details = "$text`nLido $age"
    $tip = "$text`n$age"
    if ($tip.Length -gt 63) { $tip = $tip.Substring(0, 63) }
    $notify.Text = $tip
}

# Submenu de opcoes exclusivas; cada opcao grava suas chaves e aparece marcada quando o config bate com elas.
function New-ChoiceMenu([string]$text, [object[]]$choices) {
    $menuItem = New-Object System.Windows.Forms.ToolStripMenuItem $text
    foreach ($choice in $choices) {
        $item = New-Object System.Windows.Forms.ToolStripMenuItem $choice.Text
        $item.Tag = $choice.Values
        $item.add_Click({ param($sender, $e) Save-Config $sender.Tag; Update-Tray })
        $menuItem.DropDownItems.Add($item) | Out-Null
    }
    $menuItem.DropDown.add_Opening({
        param($sender, $e)
        foreach ($i in $sender.Items) { $i.Checked = Test-ConfigMatch $i.Tag }
    })
    return $menuItem
}

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$menu.Items.Add('Atualizar', $null, { Update-Tray }) | Out-Null
$menu.Items.Add((New-ChoiceMenu 'Visual' @($visuals.Keys | ForEach-Object { @{ Text = $_; Values = @{ visual = $_ } } }))) | Out-Null

$settingsMenu = New-Object System.Windows.Forms.ToolStripMenuItem "Configura$([char]0xE7)$([char]0xF5)es"
# Cada passo do slider grava o config e redesenha o icone, que serve de previa.
$usageColors = Get-UsageColors
$colorSlider = New-Object UsageTray.RangeSlider
$colorSlider.LowLabel = 'Amarelo'
$colorSlider.HighLabel = 'Vermelho'
$colorSlider.LowColor = $usageColors.Green
$colorSlider.MidColor = $usageColors.Yellow
$colorSlider.HighColor = $usageColors.Red
$colorSlider.add_ValueChanged({ param($sender, $e) Save-Config @{ amarelo_acima_de = $sender.Low; vermelho_acima_de = $sender.High }; Update-Tray })
$colorsMenu = New-Object System.Windows.Forms.ToolStripMenuItem 'Cores'
$colorsMenu.DropDownItems.Add((New-Object System.Windows.Forms.ToolStripControlHost $colorSlider)) | Out-Null
$colorsMenu.DropDown.add_Opening({ $colorSlider.SetValues([int]$script:cfg.amarelo_acima_de, [int]$script:cfg.vermelho_acima_de) })
$settingsMenu.DropDownItems.Add($colorsMenu) | Out-Null
$settingsMenu.DropDownItems.Add((New-ChoiceMenu 'Aviso' @(
    @{ Text = 'Em 75%'; Values = @{ aviso_acima_de = @(75) } }
    @{ Text = 'Em 80%'; Values = @{ aviso_acima_de = @(80) } }
    @{ Text = 'Em 90%'; Values = @{ aviso_acima_de = @(90) } }
    @{ Text = 'Em 95%'; Values = @{ aviso_acima_de = @(95) } }
    @{ Text = 'Desligado'; Values = @{ aviso_acima_de = @() } }
))) | Out-Null
$settingsMenu.DropDownItems.Add((New-ChoiceMenu 'Intervalo' @(
    @{ Text = '15 segundos'; Values = @{ intervalo_segundos = 15 } }
    @{ Text = '30 segundos'; Values = @{ intervalo_segundos = 30 } }
    @{ Text = '1 minuto'; Values = @{ intervalo_segundos = 60 } }
    @{ Text = '5 minutos'; Values = @{ intervalo_segundos = 300 } }
))) | Out-Null
$startupItem = New-Object System.Windows.Forms.ToolStripMenuItem 'Iniciar com o Windows'
$startupItem.add_Click({ Set-StartWithWindows (-not (Test-Path $startupLink)) })
$settingsMenu.DropDownItems.Add($startupItem) | Out-Null
$settingsMenu.DropDownItems.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
$settingsMenu.DropDownItems.Add("Abrir configura$([char]0xE7)$([char]0xE3)o", $null, { Open-ConfigFile }) | Out-Null
$settingsMenu.DropDown.add_Opening({ $startupItem.Checked = Test-Path $startupLink })
$menu.Items.Add($settingsMenu) | Out-Null

$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
$menu.Items.Add('Sair', $null, {
    $notify.Visible = $false
    [System.Windows.Forms.Application]::Exit()
}) | Out-Null
Set-ModernMenu $menu
$notify.ContextMenuStrip = $menu

$notify.add_MouseClick({
    param($sender, $e)
    if ($e.Button -eq 'Left') {
        Update-Tray
        $notify.ShowBalloonTip(4000, 'Uso do Claude Code', $script:details, 'Info')
    }
})

$timer.Interval = 1000 * [int]$script:cfg.intervalo_segundos
$timer.add_Tick({ Update-Tray })
$timer.Start()

Update-Tray
[System.Windows.Forms.Application]::Run()
$notify.Dispose()
$mutex.ReleaseMutex()
