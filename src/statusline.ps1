# Status line do Claude Code: grava os limites de uso num cache lido pelo icone da bandeja, sem imprimir nada.
$data = Join-Path (Split-Path $PSScriptRoot -Parent) 'data'
New-Item -ItemType Directory -Force $data | Out-Null
$raw = [Console]::In.ReadToEnd()
$utf8 = New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText((Join-Path $data 'raw-last.json'), $raw, $utf8)
try { $json = $raw | ConvertFrom-Json } catch { exit }
if (-not $json.rate_limits) { exit }
$cache = @{ updated_at = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds(); rate_limits = $json.rate_limits } | ConvertTo-Json -Depth 5 -Compress
$tmp = Join-Path $data 'usage-cache.json.tmp'
$dst = Join-Path $data 'usage-cache.json'
[IO.File]::WriteAllText($tmp, $cache, $utf8)
Move-Item -LiteralPath $tmp -Destination $dst -Force
