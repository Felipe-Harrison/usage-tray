# Contrato do cache de uso

O usage-tray tem duas pontas: os **providers**, que sabem ler o uso de uma ferramenta (Claude Code, Codex CLI...), e as **telas**, que mostram esse uso (o ícone do Windows, um widget no Linux...). As duas pontas só conversam por um arquivo, sempre no mesmo formato. Um provider novo funciona em todas as telas, e uma tela nova mostra todos os providers.

```
provider ──grava──> ~/.usage-tray/usage/<provider>.json <──lê── tela
```

O formato está formalizado no [`usage-cache.schema.json`](usage-cache.schema.json) (JSON Schema). Este texto explica as regras.

## Onde fica

O estado do usuário mora fora da pasta instalada, numa pasta que providers e telas de qualquer sistema acham sem configuração:

| Sistema | Pasta |
|---|---|
| Windows | `%USERPROFILE%\.usage-tray` |
| Linux, macOS | `~/.usage-tray` |

A variável de ambiente `USAGE_TRAY_HOME`, quando existe, substitui essa pasta. É útil em testes e para separar contas. Todo provider e toda tela resolvem a pasta da mesma forma: `USAGE_TRAY_HOME`, ou `.usage-tray` na home do usuário.

```
~/.usage-tray/
  usage/<provider>.json   o contrato: é o que as telas leem
  raw/<provider>.json     o que o provider recebeu da ferramenta, para diagnóstico
  config.json             ajustes do usuário, que sobrepõem os padrões da tela
```

## Exemplo

`~/.usage-tray/usage/claude.json`:

```json
{
  "schema": 1,
  "provider": "claude",
  "updated_at": 1797450000,
  "windows": [
    { "id": "five_hour", "window_seconds": 18000,  "used_percentage": 42, "resets_at": 1797453600 },
    { "id": "seven_day", "window_seconds": 604800, "used_percentage": 57, "resets_at": 1797717600 }
  ]
}
```

| Campo | Tipo | Conteúdo |
|---|---|---|
| `schema` | inteiro | Versão do contrato, hoje `1`. |
| `provider` | string | Identificador em minúsculas (`claude`, `codex`). É o nome do arquivo. |
| `updated_at` | inteiro | Momento da leitura, em epoch Unix (segundos, UTC). A tela mostra "lido há X min" a partir dele. |
| `windows` | lista | As janelas de limite do plano, da principal para a secundária. Pelo menos uma. |
| `windows[].id` | string | Identificador estável da janela dentro do provider. |
| `windows[].window_seconds` | inteiro | Duração da janela. A tela deriva o rótulo dela: `18000` vira "5h", `604800` vira "Sem". |
| `windows[].used_percentage` | número | Uso de 0 a 100. |
| `windows[].resets_at` | inteiro | Fim da janela atual, em epoch Unix (segundos, UTC). |

## Implementações do contrato

Os nomes dos campos e a pasta existem num lugar só de cada lado. Providers e telas usam esses módulos, sem montar o JSON à mão:

| Lado | Módulo | Oferece |
|---|---|---|
| Escrita (providers, Python) | `providers/usage_cache.py` | `state_dir()`, `Window`, `write_usage()`, `write_raw()` |
| Leitura (tela do Windows, PowerShell) | `platforms/windows/lib/usage.ps1` | `Get-UsageStateDir`, `Read-UsageCache` |

Todo provider implementa a interface `providers/base.py`: devolve uma lista de `Window`, e o `write_usage` grava. O `providers/claude/provider.py` é o exemplo; o passo a passo está em "Criar um provider", no `CONTRIBUTING.md`. Uma tela de outro sistema lê o arquivo com a biblioteca de JSON da sua linguagem, seguindo as regras abaixo.

## Regras para quem escreve um provider

- **Só fatos, nada de tela.** Sem rótulo, cor ou texto traduzido: o provider entrega a duração, e a tela decide como chamar a janela no idioma dela.
- **A ordem importa.** A primeira janela é a principal: define a cor do ícone e dispara os avisos.
- **Escrita atômica.** Grave em `<arquivo>.tmp` e renomeie por cima do definitivo (`os.replace`, `Move-Item -Force`). A tela lê a qualquer momento e nunca pode pegar um arquivo pela metade.
- **Sem leitura, sem arquivo novo.** Se a fonte não trouxe os limites, não grave: a tela continua com a última leitura válida e mostra a idade dela.
- **O bruto vai à parte.** O que o provider recebeu da ferramenta pode ser gravado em `raw/<provider>.json`, para diagnóstico. A tela nunca lê esse arquivo.
- **Hora em UTC, em segundos.** Converter para o fuso local é trabalho da tela.

## Regras para quem escreve uma tela

- **Confira o `schema`.** Arquivo com versão que a tela não conhece conta como "sem dados", nunca como erro.
- **Janela vencida conta como renovada.** Se `resets_at` já passou, o uso daquela janela é desconhecido até a próxima leitura, e não o último número gravado.
- **Ignore campos que não conhece.** Isso permite acrescentar campos sem subir a versão.

## Versão do contrato

Acrescentar um campo opcional não muda o `schema`. Remover ou mudar o sentido de um campo muda: o `schema` sobe para `2`, e as telas passam a aceitar as duas versões por um tempo.
