# Gera o zip distribuivel do pacote; o estado do usuario fica fora dele, em ~/.usage-tray.
param([string]$Out = (Join-Path $env:USERPROFILE 'Downloads\usage-tray.zip'))
$root = Split-Path $PSScriptRoot -Parent
$stage = Join-Path $env:TEMP 'usage-tray-pack'
Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory $stage | Out-Null
# Mesma lista do $package em platforms\windows\install.ps1.
foreach ($item in 'install.cmd', 'README.md', 'CONTRIBUTING.md', 'LICENSE', 'bin', 'providers', 'platforms', 'docs') {
    Copy-Item (Join-Path $root $item) $stage -Recurse
}
Get-ChildItem $stage -Recurse -Directory -Filter __pycache__ | Remove-Item -Recurse -Force
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $Out -Force
Remove-Item $stage -Recurse -Force
Write-Host "Pacote gerado: $Out"
