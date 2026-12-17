# Status line do Claude Code: traduz o rate_limits para o cache de uso (docs/usage-cache.md), sem imprimir nada.
. (Join-Path $PSScriptRoot 'lib\usage.ps1')
$provider = 'claude'

$raw = [Console]::In.ReadToEnd()
Write-UsageRaw $provider $raw
try { $limits = ($raw | ConvertFrom-Json).rate_limits } catch { exit }
if (-not $limits) { exit }

# Chaves do rate_limits do Claude Code, da janela principal para a secundaria, com a duracao em segundos.
$windows = foreach ($w in @(@{ Key = 'five_hour'; Seconds = 5 * 3600 }, @{ Key = 'seven_day'; Seconds = 7 * 86400 })) {
    $src = $limits.($w.Key)
    if ($null -eq $src -or $null -eq $src.used_percentage -or $null -eq $src.resets_at) { continue }
    try { New-UsageWindow -Id $w.Key -WindowSeconds $w.Seconds -UsedPercentage $src.used_percentage -ResetsAt $src.resets_at } catch { }
}
Write-UsageCache $provider @($windows)
