# Contrato do cache de uso (docs/usage-cache.md): pasta de estado, formato e escrita atomica.
# Unico lugar do lado PowerShell que conhece os nomes dos campos do JSON.

function Get-UsageStateDir {
    if ($env:USAGE_TRAY_HOME) { return $env:USAGE_TRAY_HOME }
    return Join-Path $env:USERPROFILE '.usage-tray'
}

function Get-UsageCachePath([string]$Provider) { Join-Path (Get-UsageStateDir) "usage\$Provider.json" }

function Write-UsageAtomic([string]$Path, [string]$Text) {
    New-Item -ItemType Directory -Force (Split-Path $Path -Parent) | Out-Null
    [IO.File]::WriteAllText("$Path.tmp", $Text, (New-Object System.Text.UTF8Encoding($false)))
    Move-Item -LiteralPath "$Path.tmp" -Destination $Path -Force
}

function New-UsageWindow([string]$Id, [long]$WindowSeconds, [double]$UsedPercentage, [long]$ResetsAt) {
    return [ordered]@{ id = $Id; window_seconds = $WindowSeconds; used_percentage = $UsedPercentage; resets_at = $ResetsAt }
}

function Write-UsageRaw([string]$Provider, [string]$Text) {
    Write-UsageAtomic (Join-Path (Get-UsageStateDir) "raw\$Provider.json") $Text
}

# Janelas da principal para a secundaria; sem janelas, nao grava.
function Write-UsageCache([string]$Provider, [object[]]$Windows) {
    if (-not $Windows) { return }
    $usage = [ordered]@{ schema = 1; provider = $Provider; updated_at = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds(); windows = @($Windows) }
    Write-UsageAtomic (Get-UsageCachePath $Provider) ($usage | ConvertTo-Json -Depth 5 -Compress)
}

# Devolve @{ UpdatedAt; Windows } com Id, WindowSeconds, UsedPercentage e ResetsAt; $null se falta, e invalido ou de outro schema.
function Read-UsageCache([string]$Provider) {
    $path = Get-UsageCachePath $Provider
    if (-not (Test-Path $path)) { return $null }
    try { $usage = Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json } catch { return $null }
    if ($usage.schema -ne 1) { return $null }
    $windows = @(foreach ($w in @($usage.windows)) {
        [pscustomobject]@{ Id = $w.id; WindowSeconds = [long]$w.window_seconds; UsedPercentage = [double]$w.used_percentage; ResetsAt = [long]$w.resets_at }
    })
    if (-not $windows.Count) { return $null }
    return @{ UpdatedAt = [long]$usage.updated_at; Windows = $windows }
}
