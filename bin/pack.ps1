# Gera o zip distribuivel do pacote; o estado do usuario fica fora dele, em ~/.usage-tray.
param([string]$Out = (Join-Path $env:USERPROFILE 'Downloads\usage-tray.zip'))
$root = Split-Path $PSScriptRoot -Parent
$stage = Join-Path $env:TEMP 'usage-tray-pack'
Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory $stage, (Join-Path $stage 'config') | Out-Null
foreach ($item in 'install.cmd', 'README.md', 'CONTRIBUTING.md', 'LICENSE', 'bin', 'src', 'docs', 'config\tray.default.json') {
    Copy-Item (Join-Path $root $item) ([IO.Path]::Combine($stage, (Split-Path $item -Parent))) -Recurse
}
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $Out -Force
Remove-Item $stage -Recurse -Force
Write-Host "Pacote gerado: $Out"
