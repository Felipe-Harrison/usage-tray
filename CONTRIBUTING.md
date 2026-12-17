# Contribuindo

## Estrutura

```
usage-tray/
  install.cmd              duplo clique para instalar
  .github/workflows/
    release.yml            valida os PRs e publica a release a cada push na main
  bin/
    install.ps1            instala ou reinstala
    uninstall.ps1          remove tudo
    start-tray.vbs         sobe o ícone sem janela (usado pelo atalho de inicialização)
    pack.ps1               gera o zip para distribuir
    render-preview.ps1     gera docs/img/estados.png com todos os visuais
    release-info.ps1       calcula a próxima versão e as notas a partir dos commits
  src/
    tray.ps1               o app: config, cache, tooltip, avisos, menu
    lib/
      icon.ps1             carrega os visuais e transforma o desenho em ícone
      menu.ps1             tema do menu de contexto (claro/escuro, cantos arredondados) e slider
    visuals/               um arquivo por visual do ícone
      mascot.ps1
      number.ps1
      spark.ps1
    statusline.py          status line: grava o cache (sem saída no terminal)
    statusline.ps1         o mesmo status line em PowerShell, para máquina sem Python
    settings_edit.py       grava ou remove o statusLine do settings.json, preservando o resto
  config/
    tray.default.json      valores padrão (versionado)
    tray.json              ajuste local do usuário (fora do git)
  data/                    gerado em uso (fora do git)
    usage-cache.json       último uso lido
    raw-last.json          último JSON bruto do Claude Code: primeiro lugar a olhar em bug
  docs/
    INSTALL-PROMPT.md      prompt para o Claude Code instalar quando o instalador não consegue
    img/estados.png        imagem do README, gerada pelo render-preview.ps1
```

Os scripts acham as outras pastas a partir da própria localização. Por isso, a pasta inteira pode morar em qualquer lugar.

## Ambiente de desenvolvimento

1. Clone o repo e rode `install.cmd`. Ele copia o pacote para `<config>/usage-tray` e sobe o ícone de lá.
2. Depois de editar, rode `install.cmd` de novo: ele reinstala e reinicia o ícone.
   Edite sempre o clone: a pasta `<config>/usage-tray` é sobrescrita a cada instalação.
3. Para ver erros, rode o ícone num terminal visível: `powershell -STA -File src\tray.ps1`. Feche antes a instância da bandeja (botão direito, "Sair"), porque só uma roda por vez.

## Criar um visual

Cada arquivo de `src/visuals` é um visual. O nome do arquivo, sem o `.ps1`, é o nome que aparece no menu e no `config/tray.json`.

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

- **Só ASCII nos `.ps1`.** O PowerShell 5.1 lê um arquivo sem BOM como ANSI. Acentos entram por `[char]0xE1` e afins.
- **Comentários curtos**, de uma ou duas linhas, dizendo o que o código faz.
- **PowerShell 5.1**, que é o que vem no Windows. C# dentro de `Add-Type` precisa compilar como C# 5 (sem `=>` em membro nem `$"..."`).
- **Tooltip com até 63 caracteres.** O `NotifyIcon.Text` lança exceção acima disso. O `tray.ps1` corta, mas mantenha o texto curto.
- **Item novo na raiz do pacote** entra nas listas do `bin/install.ps1` (`$package`) e do `bin/pack.ps1`. Arquivo dentro de `bin`, `src` ou `docs` entra sozinho.
- Mudou um visual? Rode o `render-preview.ps1` e inclua a imagem nova no commit.

## Branches, commits e versões

O projeto segue git flow:

| Branch | Papel | Recebe |
|---|---|---|
| `main` | versão oficial; cada versão vira uma release com o zip | PR da `develop`, por **rebase** |
| `develop` | prévia da próxima versão | PR de `feature/*`, por **squash** |
| `feature/<nome>` | uma mudança por branch, criada a partir da `develop` | seus commits |

Commits e títulos de PR seguem o [Conventional Commits](https://www.conventionalcommits.org/pt-br/), com o tipo em inglês e a descrição em português. O tipo define a próxima versão:

| Tipo | Versão | Exemplo |
|---|---|---|
| `feat!:`, `fix!:` ou `BREAKING CHANGE:` no corpo | major (1.0.0 → 2.0.0) | `feat!: troca o formato do tray.json` |
| `feat:` | minor (0.1.0 → 0.2.0) | `feat: menu de configuração no botão direito` |
| `fix:` | patch (0.2.0 → 0.2.1) | `fix: slider não grava ao usar o teclado` |
| `docs:`, `chore:`, `refactor:`, `perf:`, `test:`, `ci:`, `build:`, `style:`, `revert:` | não gera release | `docs: explica o slider no CONTRIBUTING` |

O escopo é opcional: `feat(menu): ...`. Como o PR para a `develop` entra por squash, **o título do PR é o commit que conta**. O workflow recusa título fora do padrão. Os commits internos da branch são livres.

### Lançar uma versão
1. Abra um PR da `develop` para a `main`. O job `preview` mostra no resumo a versão que o merge vai gerar e a prévia das notas.
2. Faça o merge com **Rebase and merge**. O job `release` gera o zip com o `bin/pack.ps1`, cria a tag `vX.Y.Z` e publica a release, com as notas agrupadas em novidades, correções e mudanças que quebram.
3. Realinhe a `develop` com a `main`. O rebase reescreve os hashes, e sem isso o próximo PR mostraria os mesmos commits de novo:

   ```
   git checkout develop
   git fetch origin
   git reset --hard origin/main
   git push --force-with-lease origin develop
   ```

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

O `resets_at` é um epoch Unix em segundos (UTC). O `statusline.py` grava o JSON bruto em `data/raw-last.json` e o bloco `rate_limits` em `data/usage-cache.json`, com `updated_at`. A escrita do cache é atômica (`.tmp` e depois `os.replace`). Ele não imprime nada.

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

O clique grava as chaves no `config/tray.json` (`Save-Config`) e relê tudo. A cada abertura do submenu, fica marcada a opção cujas chaves batem com o config atual. Se nenhuma bate, como num valor editado à mão, nenhuma fica marcada. Para criar uma opção, basta acrescentar uma linha. Para criar um ajuste novo, crie a chave no `tray.default.json`, leia ela no `Update-Tray` e documente na tabela do README.

O submenu "Cores" hospeda o `UsageTray.RangeSlider` (C# no `lib/menu.ps1`) num `ToolStripControlHost`. São dois pontos, amarelo e vermelho, que não se cruzam, com passo de 5%. A trilha usa as cores do `Get-UsageColors` do `lib/icon.ps1`, as mesmas do ícone. O controle só conhece `Low`, `High` e o evento `ValueChanged`. Quem liga ele às chaves do config é o `tray.ps1`: cada passo grava o `tray.json` e redesenha o ícone, que serve de prévia. Pelo teclado, as setas movem o ponto ativo e o Tab alterna entre os dois. O tema chega pelo `SetTheme`, chamado a cada abertura junto com o renderer.

### Duas contas ao mesmo tempo
Sessões com `CLAUDE_CONFIG_DIR` diferente sobrescrevem o mesmo cache, e o ícone alterna entre as contas. O JSON do status line não traz identificação de conta. Para separar:
1. Gravar um cache por conta em `data/`, com o nome derivado do `CLAUDE_CONFIG_DIR`, que o processo do status line herda.
2. Fazer o `tray.ps1` ler vários caches: um ícone por conta, ou a conta de maior uso.
3. Lembrar que cada diretório de config tem o próprio `settings.json` e precisa da chave `statusLine`.

## Diagnóstico de bugs

| Sintoma | Onde olhar |
|---|---|
| Ícone sempre `--` | O `data/usage-cache.json` existe? Se não existe, confira se o `data/raw-last.json` ainda tem `rate_limits`. |
| `raw-last.json` sem `rate_limits` ou com formato diferente | O Claude Code mudou o contrato do status line. Ajuste a leitura no `statusline.py` e no `Update-Tray`. |
| `raw-last.json` não se atualiza | O status line não está rodando. Confira a chave `statusLine` no `settings.json`, se o `python` está no PATH e o erro com `echo {} \| python src/statusline.py`. |
| Instalador falha com "Falha ao gravar o settings.json" | O `settings.json` não é um JSON válido. Corrija (o backup fica em `.bak-usage-tray`) e rode de novo. |
| Caminho com espaço quebra o comando | O PowerShell 5.1 remove aspas de argumentos passados a executáveis. Por isso o comando vai ao `settings_edit.py` pela variável `USAGE_TRAY_COMMAND`. |
| Ícone sumiu | O processo morreu. Rode `powershell -STA -File src\tray.ps1` num terminal visível para ver o erro. |
| Mudança no `config/tray.json` não aplica | JSON inválido faz o ícone usar só os padrões. Valide o arquivo. |
| Horário de reset errado | O `resets_at` deixou de ser epoch em segundos. Confira no `raw-last.json` e ajuste o `Format-Reset`. |
| Acento quebrado no tooltip ou no menu | Algum `.ps1` ganhou caractere fora do ASCII. |
| Release não saiu depois do merge na `main` | Veja o resumo do job `release` na aba Actions: sem `feat`/`fix` desde a última tag, não há versão nova. Rode `bin\release-info.ps1` no clone para ver o que ele calcula. |
| PR para a `develop` vermelho no job `pr-title` | O título não segue o Conventional Commits. Edite o título: o job roda de novo sozinho. |
