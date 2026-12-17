# Instala o icone de uso do Claude Code na bandeja: copia os arquivos, configura o statusLine e o inicio com o Windows.
param(
    [string]$ClaudeDir = $(if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }),
    [switch]$NoStart
)
$ErrorActionPreference = 'Stop'
# Itens do pacote; o estado do usuario fica em $state, fora da pasta instalada.
$package = 'install.cmd', 'README.md', 'CONTRIBUTING.md', 'LICENSE', 'bin', 'src', 'docs', 'config\tray.default.json'
$src = Split-Path $PSScriptRoot -Parent
$dst = Join-Path $ClaudeDir 'usage-tray'
$settingsPath = Join-Path $ClaudeDir 'settings.json'
. (Join-Path $src 'src\lib\usage.ps1')
$state = Get-UsageStateDir
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Test-Python {
    try { return ((& python -c "print(1)" 2>$null) -eq '1') } catch { return $false }
}

# 1. statusLine: recusa sobrescrever um statusLine de outra ferramenta.
$settings = $null
if (Test-Path $settingsPath) {
    $settings = Get-Content $settingsPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $current = $settings.statusLine
    if ($current -and $current.command -notlike '*usage-tray*') {
        Write-Host "Ja existe um statusLine em $settingsPath :" -ForegroundColor Yellow
        Write-Host "  $($current.command)"
        Write-Host 'O instalador nao sobrescreve. Peca ao Claude Code para instalar seguindo o docs\INSTALL-PROMPT.md, que integra os dois.' -ForegroundColor Yellow
        exit 1
    }
}

# 2. Arquivos.
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like '*usage-tray\*tray.ps1*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
New-Item -ItemType Directory -Force $dst, (Join-Path $dst 'config'), $state | Out-Null
if ((Resolve-Path $src).Path -ne (Resolve-Path $dst).Path) {
    foreach ($item in $package) { Copy-Item (Join-Path $src $item) ([IO.Path]::Combine($dst, (Split-Path $item -Parent))) -Recurse -Force }
}
# Um config\tray.json na pasta instalada vira o config.json do usuario; a pasta data dela e descartada.
$userConfig = Join-Path $state 'config.json'
$legacyConfig = Join-Path $dst 'config\tray.json'
if ((Test-Path $legacyConfig) -and -not (Test-Path $userConfig)) { Move-Item $legacyConfig $userConfig }
Remove-Item $legacyConfig, (Join-Path $dst 'data') -Recurse -Force -ErrorAction SilentlyContinue
if (-not (Test-Path $userConfig)) { Copy-Item (Join-Path $dst 'config\tray.default.json') $userConfig }
Get-ChildItem $dst -Recurse -File | Unblock-File
Write-Host "Estado do usuario: $state"

# 3. statusLine no settings.json.
$dstFwd = $dst -replace '\\', '/'
if (Test-Python) {
    $command = "python `"$dstFwd/src/statusline.py`""
} else {
    $command = "powershell -NoProfile -ExecutionPolicy Bypass -File `"$dstFwd/src/statusline.ps1`""
}
if (Test-Path $settingsPath) {
    Copy-Item $settingsPath "$settingsPath.bak-usage-tray" -Force
    if (Test-Python) {
        $env:USAGE_TRAY_COMMAND = $command
        & python (Join-Path $dst 'src\settings_edit.py') $settingsPath set
        if ($LASTEXITCODE -ne 0) { throw 'Falha ao gravar o settings.json.' }
    } else {
        $line = [pscustomobject]@{ type = 'command'; command = $command; padding = 0 }
        $settings | Add-Member -NotePropertyName statusLine -NotePropertyValue $line -Force
        [IO.File]::WriteAllText($settingsPath, ($settings | ConvertTo-Json -Depth 100), $utf8)
    }
} else {
    New-Item -ItemType Directory -Force $ClaudeDir | Out-Null
    $json = @{ statusLine = @{ type = 'command'; command = $command; padding = 0 } } | ConvertTo-Json -Depth 5
    [IO.File]::WriteAllText($settingsPath, $json, $utf8)
}
Write-Host "statusLine: $command"

if ($NoStart) { Write-Host 'Instalado sem atalho de inicializacao (-NoStart).'; exit 0 }

# 4. Inicio com o Windows e primeira execucao.
$launcher = Join-Path $dst 'bin\start-tray.vbs'
$startup = [Environment]::GetFolderPath('Startup')
Remove-Item (Join-Path $startup 'Claude Usage Tray.lnk') -ErrorAction SilentlyContinue
$lnk = Join-Path $startup 'Usage Tray.lnk'
$shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
$shortcut.TargetPath = 'wscript.exe'
$shortcut.Arguments = "`"$launcher`""
$shortcut.Save()
& wscript.exe $launcher

Write-Host ''
Write-Host "Instalado em $dst" -ForegroundColor Green
Write-Host 'O icone aparece perto do relogio (talvez na seta ^ de icones ocultos; arraste para a barra).'
Write-Host 'Os numeros chegam na primeira interacao de uma sessao do Claude Code.'
