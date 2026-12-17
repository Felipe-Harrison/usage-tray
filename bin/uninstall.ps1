# Remove o icone de uso: processo, atalho de inicializacao, statusLine proprio, a pasta instalada e o estado do usuario.
# Com -KeepData, o estado (config.json e cache) fica em USAGE_TRAY_HOME ou ~/.usage-tray.
param(
    [string]$ClaudeDir = $(if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }),
    [switch]$KeepData
)
$dst = Join-Path $ClaudeDir 'usage-tray'
$settingsPath = Join-Path $ClaudeDir 'settings.json'
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'src\lib\usage.ps1')
$state = Get-UsageStateDir

Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like '*usage-tray\*tray.ps1*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
# O nome antigo do atalho tambem sai, para quem instalou uma versao anterior.
foreach ($name in 'Usage Tray.lnk', 'Claude Usage Tray.lnk') {
    Remove-Item (Join-Path ([Environment]::GetFolderPath('Startup')) $name) -ErrorAction SilentlyContinue
}

if (Test-Path $settingsPath) {
    $settings = Get-Content $settingsPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($settings.statusLine -and $settings.statusLine.command -like '*usage-tray*') {
        Copy-Item $settingsPath "$settingsPath.bak-usage-tray" -Force
        $ok = $false
        try { & python (Join-Path $dst 'src\settings_edit.py') $settingsPath remove 2>$null; $ok = ($LASTEXITCODE -eq 0) } catch { }
        if (-not $ok) {
            $settings.PSObject.Properties.Remove('statusLine')
            [IO.File]::WriteAllText($settingsPath, ($settings | ConvertTo-Json -Depth 100), (New-Object System.Text.UTF8Encoding($false)))
        }
        Write-Host 'statusLine removido do settings.json.'
    }
}

Remove-Item $dst -Recurse -Force -ErrorAction SilentlyContinue
if ($KeepData) { Write-Host "Estado mantido em $state." }
else { Remove-Item $state -Recurse -Force -ErrorAction SilentlyContinue }
Write-Host 'Desinstalado.' -ForegroundColor Green
