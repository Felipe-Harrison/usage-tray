# Leitura do contrato do cache de uso (docs/usage-cache.md); a escrita e dos providers, em Python.
# Unico lugar do lado PowerShell que conhece os nomes dos campos do JSON.

function Get-UsageStateDir {
    if ($env:USAGE_TRAY_HOME) { return $env:USAGE_TRAY_HOME }
    return Join-Path $env:USERPROFILE '.usage-tray'
}

function Get-UsageCachePath([string]$Provider) { Join-Path (Get-UsageStateDir) "usage\$Provider.json" }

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
