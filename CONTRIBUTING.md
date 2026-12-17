# Contribuindo

## Estrutura

O projeto tem duas pontas que só conversam pelo cache de uso ([`docs/usage-cache.md`](docs/usage-cache.md)):

- **providers**, em Python: leem o uso de uma ferramenta e gravam o cache. Rodam em qualquer sistema.
- **platforms**, uma por sistema: mostram o cache na tecnologia nativa dele. A do Windows é em PowerShell e WinForms.

```
usage-tray/
  install.cmd              duplo clique para instalar no Windows
  .github/workflows/
    release.yml            valida os PRs e publica a release a cada push na main
  providers/               Python 3.8+, igual em qualquer sistema
    __init__.py            registro dos providers (all_providers)
    base.py                interface do strategy: Provider, PUSH, PULL
    usage_cache.py         contrato do cache: pasta de estado, Window e escrita
    cli.py                 preflight, install, uninstall e collect, para instaladores e telas
    claude/
      provider.py          ClaudeProvider: traduz o rate_limits e grava o statusLine
      statusline.py        o que o Claude Code chama a cada atualização (sem saída no terminal)
  platforms/
    windows/               PowerShell 5.1: tela e instalação no Windows
      tray.ps1             o app: config, cache, tooltip, avisos, menu
      config.default.json  valores padrão da tela
      install.ps1          instala ou reinstala
      uninstall.ps1        remove tudo
      start-tray.vbs       sobe o ícone sem janela (usado pelo atalho de inicialização)
      lib/
        icon.ps1           carrega os visuais e transforma o desenho em ícone
        menu.ps1           tema do menu de contexto (claro/escuro, cantos arredondados) e slider
        usage.ps1          leitura do contrato do cache e pasta de estado
      visuals/             um arquivo por visual do ícone
        mascot.ps1
        number.ps1
        spark.ps1
  bin/                     ferramentas de dev e CI
    pack.ps1               gera o zip para distribuir
    render-preview.ps1     gera docs/img/estados.png com todos os visuais
    release-info.ps1       calcula a próxima versão e as notas a partir dos commits
  docs/
    usage-cache.md         contrato do cache entre providers e telas
    usage-cache.schema.json  o mesmo contrato em JSON Schema
    INSTALL-PROMPT.md      prompt para o Claude Code instalar quando o instalador não consegue
    img/estados.png        imagem do README, gerada pelo render-preview.ps1
```

Os scripts acham as outras pastas do pacote a partir da própria localização. Por isso, a pasta inteira pode morar em qualquer lugar. Escrever o cache é só dos providers, em Python; a tela só lê.

O estado do usuário fica fora do pacote e do git, em `USAGE_TRAY_HOME` ou `~/.usage-tray` (`%USERPROFILE%\.usage-tray` no Windows):

```
~/.usage-tray/
  config.json              ajustes do usuário; sobrepõe o config.default.json da tela
  usage/claude.json        último uso lido, no contrato do docs/usage-cache.md
  raw/claude.json          último JSON bruto do Claude Code: primeiro lugar a olhar em bug
```

## Ambiente de desenvolvimento

1. Tenha o Python 3.8+ no PATH. Clone o repo e rode `.\install.cmd` (no PowerShell, com o `.\`). Ele copia o pacote para `<config>/usage-tray` e sobe o ícone de lá.
2. Depois de editar, rode `.\install.cmd` de novo: ele recria a pasta instalada e reinicia o ícone.
   Edite sempre o clone: a pasta `<config>/usage-tray` é apagada e recriada a cada instalação.
3. Para ver erros, rode o ícone num terminal visível: `powershell -STA -File platforms\windows\tray.ps1`. Feche antes a instância da bandeja (botão direito, "Sair"), porque só uma roda por vez.
4. Para testar sem mexer nas suas configurações e no seu cache, aponte o `USAGE_TRAY_HOME` para uma pasta descartável antes de rodar os scripts: `$env:USAGE_TRAY_HOME = "$env:TEMP\usage-tray-teste"`.

## Criar um provider

Um provider ensina o usage-tray a ler o uso de uma ferramenta nova. É um strategy: todo provider devolve a mesma coisa, uma lista de `Window` do contrato, e cada um implementa do seu jeito como lê a ferramenta. Ele funciona em todas as telas sem mudar nenhuma.

1. Crie `providers/<id>/provider.py` com uma classe que herda de `providers.base.Provider`:

   ```python
   from providers.base import PULL, Provider
   from providers.usage_cache import Window

   class CodexProvider(Provider):
       id = "codex"   # vira usage/codex.json
       mode = PULL    # PUSH: a ferramenta chama o provider | PULL: a tela pede a leitura

       def read(self, raw=None):
           # Lê a ferramenta e devolve as janelas, da principal para a secundária.
           return [Window(id="primary", window_seconds=5 * 3600, used_percentage=42, resets_at=1797453600)]
   ```

2. Registre a classe no `all_providers()` de `providers/__init__.py`.
3. Se a ferramenta precisa de configuração (como o `statusLine` do Claude Code), implemente `preflight`, `install` e `uninstall`. O `preflight` só confere, sem alterar nada, e devolve a mensagem que impede a instalação. Os instaladores chamam os três pelo `providers/cli.py`.
4. **push:** a ferramenta chama um script do provider, como o `claude/statusline.py`, que passa a entrada para o `read` e grava com o `write_usage`. **pull:** a tela roda `python providers/cli.py collect` no intervalo dela, e o CLI chama o `read` de cada provider pull.

Regras:
- **Nada de JSON à mão.** Monte `Window` e grave com o `write_usage`. Os nomes dos campos e a escrita atômica estão no `usage_cache.py`.
- **Sem leitura, lista vazia.** O `write_usage` não grava lista vazia, e a tela continua com a última leitura válida.
- **Entrada estranha não quebra.** O `read` descarta em silêncio o que não reconhece, sem imprimir nada: um status line que escreve no terminal aparece na interface da ferramenta.
- **Só a biblioteca padrão do Python**, para a instalação seguir sem `pip`.

## Criar um visual

Cada arquivo de `platforms/windows/visuals` é um visual. O nome do arquivo, sem o `.ps1`, é o nome que aparece no menu e no `config.json` do usuário.

1. Copie um visual parecido com o que você quer: `mascot.ps1` para pixel art, `spark.ps1` ou `number.ps1` para formas e texto.
2. Desenhe. O arquivo devolve um scriptblock que recebe três parâmetros:

   ```powershell
   # Uma linha dizendo o que o visual mostra.
   {
       param($g, $size, $state)
       # $g     System.Drawing.Graphics de um bitmap transparente de $size x $size
       # $size  lado do ícone em px: 16, 20 ou 24, conforme a escala da tela
       # $state o uso atual, veja a tabela abaixo
   }
   ```

3. Rode `bin\render-preview.ps1` e confira o seu visual nos quatro estados em `docs/img/estados.png`.
4. Reinstale e escolha o visual no submenu "Visual" do ícone.

| Campo de `$state` | Tipo | Conteúdo |
|---|---|---|
| `HasData` | bool | `$false` quando não há cache ou a janela de 5h já renovou |
| `Pct` | double | uso da janela de 5h, de 0 a 100 (0 sem dados) |
| `WeekPct` | double ou `$null` | uso da janela semanal; `$null` sem dados |
| `Text` | string | `Pct` arredondado, ou `--` sem dados |
| `Color` | Color | verde, amarelo ou vermelho pelos limites do config; cinza sem dados |

Regras:
- **Libere o que criar** (`Brush`, `Pen`, `Font`) com `.Dispose()`. O ícone redesenha a cada 30 s e vaza memória GDI se não liberar. O núcleo cuida do bitmap, do `Graphics` e do handle do ícone.
- **Não passe do `$size`.** O Windows reduz qualquer bitmap maior, e a redução borra. Para desenhar em coordenadas fixas, use `$g.ScaleTransform($size / 32, $size / 32)` e desenhe num espaço de 32 x 32, como o `spark` faz. Formas grossas ficam legíveis; detalhe fino some em 16 px.
- **Pixel art pede célula inteira:** `floor($size / colunas)` px por célula, como o `mascot` faz.
- **Use só as variáveis recebidas.** O scriptblock enxerga as variáveis do `tray.ps1`, e o PowerShell não diferencia maiúsculas: um `$iconsize` criado no seu visual pode esconder uma variável do app.
- **Se o visual der erro**, o ícone cai no primeiro visual que funcionar e escreve o erro no terminal.

## Convenções

- **Uma linguagem por camada.** Providers em Python, telas na tecnologia do sistema. Lógica de provider não se repete em PowerShell.
- **Só ASCII nos `.ps1`.** O PowerShell 5.1 lê um arquivo sem BOM como ANSI. Acentos entram por `[char]0xE1` e afins. Nas mensagens que o Python imprime, também ASCII: o console do Windows pode não estar em UTF-8.
- **Comentários curtos**, de uma ou duas linhas, dizendo o que o código faz.
- **PowerShell 5.1**, que é o que vem no Windows. C# dentro de `Add-Type` precisa compilar como C# 5 (sem `=>` em membro nem `$"..."`).
- **Tooltip com até 63 caracteres.** O `NotifyIcon.Text` lança exceção acima disso. O `tray.ps1` corta, mas mantenha o texto curto.
- **Item novo na raiz do pacote** entra nas listas do `platforms/windows/install.ps1` (`$package`) e do `bin/pack.ps1`. Arquivo dentro de `bin`, `providers`, `platforms` ou `docs` entra sozinho.
- Mudou um visual? Rode o `render-preview.ps1` e inclua a imagem nova no commit.

## Branches, commits e versões

O projeto segue git flow:

| Branch | Papel | Recebe |
|---|---|---|
| `main` | versão oficial; cada versão vira uma release com o zip | PR da `develop` ou de `hotfix/*`, por **merge commit** |
| `develop` | prévia da próxima versão | PR de `feature/*`, por **squash**; PR da `main`, por **merge commit** |
| `feature/<nome>` | uma mudança por branch, criada a partir da `develop` | seus commits |
| `hotfix/<nome>` | correção urgente, criada a partir da `main` | seus commits |

Commits e títulos de PR seguem o [Conventional Commits](https://www.conventionalcommits.org/pt-br/), com o tipo em inglês e a descrição em português. O tipo define a próxima versão:

| Tipo | Versão | Exemplo |
|---|---|---|
| `feat!:`, `fix!:` ou `BREAKING CHANGE:` no corpo | major (1.0.0 → 2.0.0) | `feat!: troca o formato do config.json` |
| `feat:` | minor (0.1.0 → 0.2.0) | `feat: menu de configuração no botão direito` |
| `fix:` | patch (0.2.0 → 0.2.1) | `fix: slider não grava ao usar o teclado` |
| `docs:`, `chore:`, `refactor:`, `perf:`, `test:`, `ci:`, `build:`, `style:`, `revert:` | não gera release | `docs: explica o slider no CONTRIBUTING` |

O escopo é opcional: `feat(menu): ...`. Como o PR de `feature/*` entra por squash, **o título do PR é o commit que conta**. O workflow recusa título fora do padrão. Os commits internos da branch são livres.

### Lançar uma versão
1. Abra um PR da `develop` para a `main`. O job `preview` mostra no resumo a versão que o merge vai gerar e a prévia das notas.
2. Faça o merge com **Create a merge commit**. O job `release` gera o zip com o `bin/pack.ps1`, cria a tag `vX.Y.Z` e publica a release, com as notas agrupadas em novidades, correções e mudanças que quebram.

O merge commit leva os commits da `develop` para a `main` sem reescrever nada, então a `develop` segue sem ajuste para a próxima versão. Para ver só as releases no histórico, use `git log --first-parent main`.

### Corrigir uma versão publicada
1. Crie `hotfix/<nome>` a partir da `main`, corrija e abra o PR para a `main` com título `fix: ...`. O merge gera a versão patch.
2. Abra um PR da `main` para a `develop` e faça o merge com **Create a merge commit**, para a correção entrar também na próxima versão.
   Squash aqui copia a correção sem registrar que a `develop` já tem a `main`: a próxima feature e a próxima release passam a conflitar nos mesmos arquivos.

Sem `feat`, `fix` ou breaking change desde a última tag, o push na `main` não gera release. Se a tag calculada já existir, o job também termina sem erro. Para conferir a versão antes do PR, rode `bin\release-info.ps1` no clone.

## Detalhes internos

### Status line
O Claude Code chama o status line a cada atualização da interface e manda um JSON pelo stdin:

```json
"rate_limits": {
  "five_hour": { "used_percentage": 28, "resets_at": 1797453600 },
  "seven_day": { "used_percentage": 57, "resets_at": 1797717600 }
}
```

O `resets_at` é um epoch Unix em segundos (UTC). O `providers/claude/statusline.py` grava o JSON bruto em `~/.usage-tray/raw/claude.json` e passa a entrada para o `ClaudeProvider.read`, que traduz o `rate_limits` em janelas: a `five_hour` vira a principal (18000 s), e a `seven_day` a secundária (604800 s). O `write_usage` grava o contrato em `~/.usage-tray/usage/claude.json`, com escrita atômica. Nada é impresso.

O `ClaudeProvider.install` grava no `settings.json` um `statusLine` com `python "<pasta instalada>/providers/claude/statusline.py"`, com backup em `.bak-usage-tray`. O `preflight` recusa a instalação quando já existe um `statusLine` de outra ferramenta, reconhecido por não conter `usage-tray` no comando.

### Cache de uso
Providers e telas só conversam pelo `~/.usage-tray/usage/<provider>.json`, no formato do [`docs/usage-cache.md`](docs/usage-cache.md). O ícone não conhece o JSON do Claude Code: lê as janelas pelo `Read-UsageCache`, usa a primeira para a cor e os avisos e deriva os rótulos ("5h", "Sem") da duração. Os nomes dos campos do JSON aparecem só no `providers/usage_cache.py` (escrita) e no `platforms/windows/lib/usage.ps1` (leitura): mudança no contrato começa neles, no `docs/usage-cache.md` e no schema.

### Ícone
- Desenhado no tamanho que o Windows reserva na bandeja, lido de `SM_CXSMICON` pela DPI. Se a escala da tela mudar, é preciso reiniciar o ícone.
- Cinza com `--`: não há cache, ou a janela de 5h passou do `resets_at` sem leitura nova.
- Avisos: uma notificação por limite de `aviso_acima_de`, uma vez por janela (a chave é o `resets_at` mais o limite).
- Uma segunda instância fecha sozinha (mutex `UsageTray`).
- Os visuais são carregados na partida: visual novo só aparece depois de reiniciar o ícone.

### Menu
O `lib/menu.ps1` troca o desenho padrão do WinForms por um renderer em C# com as cores do tema do Windows (`SystemUsesLightTheme`), relido a cada abertura. No Windows 11, os cantos arredondados e a sombra vêm do próprio sistema (`DWMWA_WINDOW_CORNER_PREFERENCE`). No Windows 10 essa chamada falha, e o menu fica com cantos retos e borda desenhada.

Os submenus "Visual", "Aviso" e "Intervalo" saem do `New-ChoiceMenu`, no `tray.ps1`. Cada opção é um hashtable com o texto e as chaves do config que ela grava:

```powershell
@{ Text = 'Amarelo 60%, vermelho 85%'; Values = @{ amarelo_acima_de = 60; vermelho_acima_de = 85 } }
```

O clique grava as chaves no `~/.usage-tray/config.json` (`Save-Config`) e relê tudo. A cada abertura do submenu, fica marcada a opção cujas chaves batem com o config atual. Se nenhuma bate, como num valor editado à mão, nenhuma fica marcada. Para criar uma opção, basta acrescentar uma linha. Para criar um ajuste novo, crie a chave no `config.default.json`, leia ela no `Update-Tray` e documente na tabela do README.

O submenu "Cores" hospeda o `UsageTray.RangeSlider` (C# no `lib/menu.ps1`) num `ToolStripControlHost`. São dois pontos, amarelo e vermelho, que não se cruzam, com passo de 5%. A trilha usa as cores do `Get-UsageColors` do `lib/icon.ps1`, as mesmas do ícone. O controle só conhece `Low`, `High` e o evento `ValueChanged`. Quem liga ele às chaves do config é o `tray.ps1`: cada passo grava o `config.json` e redesenha o ícone, que serve de prévia. Pelo teclado, as setas movem o ponto ativo e o Tab alterna entre os dois. O tema chega pelo `SetTheme`, chamado a cada abertura junto com o renderer.

### Duas contas ao mesmo tempo
Sessões com `CLAUDE_CONFIG_DIR` diferente sobrescrevem o mesmo cache, e o ícone alterna entre as contas. O JSON do status line não traz identificação de conta. Para separar:
1. Gravar um cache por conta em `~/.usage-tray/usage/`, com o `provider` derivado do `CLAUDE_CONFIG_DIR`, que o processo do status line herda (por exemplo `claude-trabalho`).
2. Fazer o `tray.ps1` ler vários caches: um ícone por conta, ou a conta de maior uso.
3. Lembrar que cada diretório de config tem o próprio `settings.json` e precisa da chave `statusLine`.

## Diagnóstico de bugs

| Sintoma | Onde olhar |
|---|---|
| Ícone sempre `--` | O `~/.usage-tray/usage/claude.json` existe e tem `"schema": 1`? Se não existe, confira se o `~/.usage-tray/raw/claude.json` ainda tem `rate_limits`. Com `USAGE_TRAY_HOME` definido, o status line (processo do Claude Code) e o ícone precisam enxergar o mesmo valor. |
| `raw/claude.json` sem `rate_limits` ou com formato diferente | O Claude Code mudou o JSON do status line. Ajuste só o `ClaudeProvider.read`: o contrato do cache e as telas não mudam. |
| `raw/claude.json` não se atualiza | O status line não está rodando. Confira a chave `statusLine` no `settings.json`, se o `python` está no PATH e o erro com `echo {} \| python providers/claude/statusline.py`. |
| Instalador diz que o `settings.json` não é um JSON válido | Corrija o arquivo (o backup fica em `.bak-usage-tray`) e rode de novo. O `preflight` confere isso antes de alterar qualquer coisa. |
| Instalador pede o Python | O `python` não está no PATH ou é mais velho que 3.8. Instale (`winget install Python.Python.3.12`), abra um terminal novo e rode de novo. |
| Ícone sumiu | O processo morreu. Rode `powershell -STA -File platforms\windows\tray.ps1` num terminal visível para ver o erro. |
| Mudança no `~/.usage-tray/config.json` não aplica | JSON inválido faz o ícone usar só os padrões. Valide o arquivo. |
| Horário de reset errado | O `resets_at` do Claude Code deixou de ser epoch em segundos. Confira no `raw/claude.json` e ajuste a tradução no status line. |
| Acento quebrado no tooltip ou no menu | Algum `.ps1` ganhou caractere fora do ASCII. |
| Release não saiu depois do merge na `main` | Veja o resumo do job `release` na aba Actions: sem `feat`/`fix` desde a última tag, não há versão nova. Rode `bin\release-info.ps1` no clone para ver o que ele calcula. |
| PR para a `develop` vermelho no job `pr-title` | O título não segue o Conventional Commits. Edite o título: o job roda de novo sozinho. |
