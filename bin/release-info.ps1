# Calcula a proxima versao e as notas a partir dos Conventional Commits desde a ultima tag v*.
# Com -Title, so valida se o titulo segue o padrao.
param(
    [string]$Title,
    [string]$NotesOut
)
$ErrorActionPreference = 'Stop'
$pattern = '^(?<type>feat|fix|docs|chore|refactor|perf|test|ci|build|style|revert)(\([^)]+\))?(?<bang>!)?: (?<desc>\S.*)$'

if ($PSBoundParameters.ContainsKey('Title')) {
    if ($Title -cmatch $pattern) { Write-Host "Titulo no padrao: $Title"; return }
    throw "Titulo fora do padrao Conventional Commits: '$Title'. Exemplo: 'feat: menu de configuracao' ou 'fix: slider nao grava'."
}

# Saida do git em UTF-8, para os acentos das mensagens chegarem inteiros.
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$previous = git tag -l 'v*' --sort=-v:refname | Where-Object { $_ -match '^v\d+\.\d+\.\d+$' } | Select-Object -First 1
$range = if ($previous) { "$previous..HEAD" } else { 'HEAD' }
$log = (git log --no-merges --format='%h%x1f%s%x1f%b%x1e' $range) -join "`n"
if ($LASTEXITCODE) { throw "Falha ao ler o git log de $range." }

$sections = [ordered]@{ breaking = @(); feat = @(); fix = @() }
foreach ($entry in ($log -split [char]0x1E)) {
    $parts = $entry.Trim() -split [char]0x1F
    if ($parts.Count -lt 2 -or $parts[1] -cnotmatch $pattern) { continue }
    $line = "- $($Matches.desc) ($($parts[0]))"
    if ($Matches.bang -or ($parts.Count -gt 2 -and $parts[2] -cmatch '(?m)^BREAKING[ -]CHANGE:')) { $sections.breaking += $line }
    elseif ($Matches.type -eq 'feat') { $sections.feat += $line }
    elseif ($Matches.type -eq 'fix') { $sections.fix += $line }
}

$base = if ($previous) { [version]$previous.TrimStart('v') } else { [version]'0.0.0' }
$version = $null
if ($sections.breaking.Count) { $version = '{0}.0.0' -f ($base.Major + 1) }
elseif ($sections.feat.Count) { $version = '{0}.{1}.0' -f $base.Major, ($base.Minor + 1) }
elseif ($sections.fix.Count) { $version = '{0}.{1}.{2}' -f $base.Major, $base.Minor, ($base.Build + 1) }

$headings = @{
    breaking = "Mudan$([char]0xE7)as que quebram"
    feat     = 'Novidades'
    fix      = "Corre$([char]0xE7)$([char]0xF5)es"
}
$notes = foreach ($key in $sections.Keys) {
    if ($sections[$key].Count) { "## $($headings[$key])"; $sections[$key]; '' }
}
if ($NotesOut) { [IO.File]::WriteAllText($NotesOut, ($notes -join "`n"), (New-Object System.Text.UTF8Encoding($false))) }

[pscustomobject]@{ Previous = $previous; Version = $version; Notes = ($notes -join "`n") }
