# Instala o usage-tray no Windows: confere o Python, copia o pacote, liga os providers e sobe o icone com o Windows.
param(
    [string]$ClaudeDir = $(if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }),
    [switch]$NoStart,
    [switch]$CodexOnly
)
$ErrorActionPreference = 'Stop'
# Itens do pacote, os mesmos do bin\pack.ps1; o estado do usuario fica fora da pasta instalada.
$package = 'install.cmd', 'README.md', 'CONTRIBUTING.md', 'LICENSE', 'bin', 'providers', 'platforms', 'docs'
$src = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$dst = Join-Path $ClaudeDir 'usage-tray'
. (Join-Path $PSScriptRoot 'lib\usage.ps1')
$state = Get-UsageStateDir

function Invoke-Providers([string]$root, [string]$command) {
    $selection = if ($CodexOnly) { @('--provider', 'codex') } else { @() }
    $out = & python (Join-Path $root 'providers\cli.py') $command --package $dst --claude-dir $ClaudeDir @selection 2>&1
    $code = $LASTEXITCODE
    $out | Where-Object { "$_" } | ForEach-Object { Write-Host "$_" }
    return $code
}

# 1. Python 3.8+: os providers rodam nele.
$pythonOk = $false
try { $pythonOk = ((& python -c "import sys; print(sys.version_info >= (3, 8))" 2>$null) -eq 'True') } catch { }
if (-not $pythonOk) {
    Write-Host 'O usage-tray precisa do Python 3.8 ou mais novo no PATH (comando python).' -ForegroundColor Yellow
    Write-Host 'Instale com: winget install Python.Python.3.12' -ForegroundColor Yellow
    Write-Host 'Depois abra um terminal novo e rode o install.cmd de novo. Nada foi alterado.'
    exit 1
}

# 2. Cada provider confere se pode se instalar, sem alterar nada.
if ((Invoke-Providers $src 'preflight') -ne 0) { Write-Host 'Instalacao cancelada; nada foi alterado.' -ForegroundColor Yellow; exit 1 }

# 3. Arquivos: a pasta instalada e so codigo, entao e recriada do zero.
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like '*usage-tray\*tray.ps1*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
New-Item -ItemType Directory -Force $state | Out-Null
$userConfig = Join-Path $state 'config.json'
# Um config\tray.json numa pasta instalada antiga vira o config.json do usuario.
$legacyConfig = Join-Path $dst 'config\tray.json'
if ((Test-Path $legacyConfig) -and -not (Test-Path $userConfig)) { Move-Item $legacyConfig $userConfig }
if ((Resolve-Path $src).Path -ne [IO.Path]::GetFullPath($dst)) {
    Remove-Item $dst -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force $dst | Out-Null
    foreach ($item in $package) { Copy-Item (Join-Path $src $item) $dst -Recurse -Force }
    Get-ChildItem $dst -Recurse -Directory -Filter __pycache__ | Remove-Item -Recurse -Force
}
if ($CodexOnly) {
    $stored = if (Test-Path -LiteralPath $userConfig) {
        Get-Content -LiteralPath $userConfig -Raw -Encoding UTF8 | ConvertFrom-Json
    } else { [pscustomobject]@{} }
    $stored | Add-Member -NotePropertyName provider -NotePropertyValue 'codex' -Force
    [IO.File]::WriteAllText($userConfig, ($stored | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
} elseif (-not (Test-Path -LiteralPath $userConfig)) {
    Copy-Item (Join-Path $dst 'platforms\windows\config.default.json') $userConfig
}
Get-ChildItem $dst -Recurse -File | Unblock-File
Write-Host "Estado do usuario: $state"

# 4. Providers: cada um se liga a sua ferramenta (o Claude grava o statusLine no settings.json).
if ((Invoke-Providers $dst 'install') -ne 0) { throw 'Falha ao instalar os providers.' }

if ($NoStart) { Write-Host 'Instalado sem atalho de inicializacao (-NoStart).'; exit 0 }

# 5. Inicio com o Windows e primeira execucao.
$launcher = Join-Path $dst 'platforms\windows\start-tray.vbs'
$startup = [Environment]::GetFolderPath('Startup')
Remove-Item (Join-Path $startup 'Claude Usage Tray.lnk') -ErrorAction SilentlyContinue
$shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path $startup 'Usage Tray.lnk'))
$shortcut.TargetPath = 'wscript.exe'
$shortcut.Arguments = "`"$launcher`""
$shortcut.Save()
& wscript.exe $launcher

Write-Host ''
Write-Host "Instalado em $dst" -ForegroundColor Green
Write-Host 'O icone aparece perto do relogio (talvez na seta ^ de icones ocultos; arraste para a barra).'
Write-Host 'Escolha Claude Code ou Codex no submenu Fonte.'
