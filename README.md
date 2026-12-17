# usage-tray

Ícone na bandeja do Windows que mostra o uso do plano do Claude Code: a janela de 5h e a janela semanal, com o horário de reset.

![Estados do ícone](docs/img/estados.png)

- A cor segue o uso da janela de 5h: verde, amarelo e vermelho, com limites que você ajusta.
- Passar o mouse mostra os dois percentuais e os horários de reset. O clique esquerdo abre os detalhes num balão.
- Uma notificação do Windows avisa quando o uso passa de um limite, uma vez por janela.
- O botão direito abre o menu: atualizar, trocar o visual, configurar e sair.

## Requisitos

- Windows 10 ou 11.
- Claude Code com login por assinatura (Pro ou Max), que tem limite de plano para mostrar.
- Python é opcional: sem ele, o status line roda em PowerShell.

## Instalação

1. Baixe o `usage-tray.zip` da [última versão](https://github.com/Felipe-Harrison/usage-tray/releases/latest) e extraia em qualquer pasta.
2. Dê um duplo clique em `install.cmd`.

Os números aparecem na primeira interação de uma sessão do Claude Code. O ícone pode estar na área de ícones ocultos (a seta `^` perto do relógio): arraste ele para a barra.

O instalador:
- copia o pacote para `<config>/usage-tray`, onde `<config>` é o `CLAUDE_CONFIG_DIR`, ou `%USERPROFILE%\.claude` se a variável não existir;
- grava o `statusLine` no `settings.json`, com backup em `settings.json.bak-usage-tray`;
- cria a pasta `%USERPROFILE%\.usage-tray`, onde ficam as suas configurações e o cache de uso, separados do código;
- cria o atalho na pasta Inicializar e sobe o ícone.

Rodar de novo é seguro: o instalador reinstala o código por cima, não toca na `.usage-tray` e reinicia o ícone.

**Já usa outro status line?** O instalador para sem alterar nada. Abra o Claude Code na pasta extraída e cole o prompt do [`docs/INSTALL-PROMPT.md`](docs/INSTALL-PROMPT.md): o Claude integra os dois com o seu aval.

**Desinstalar:** `powershell -ExecutionPolicy Bypass -File <config>\usage-tray\bin\uninstall.ps1`. Isso remove o processo, o atalho, o `statusLine` (só se for o nosso), a pasta instalada e a `.usage-tray`. Para manter as suas configurações, acrescente `-KeepData`.

## Configuração

O submenu "Configurações" do botão direito ajusta as cores, o aviso, o intervalo e o início com o Windows. Ele grava no `%USERPROFILE%\.usage-tray\config.json`, que sobrepõe, chave a chave, os padrões do `config/tray.default.json` do pacote. Para guardar esse estado em outra pasta, defina a variável de ambiente `USAGE_TRAY_HOME`. O item "Abrir configuração" abre esse arquivo para os ajustes que o menu não cobre:

```json
{
  "visual": "mascot",
  "amarelo_acima_de": 50,
  "vermelho_acima_de": 75,
  "aviso_acima_de": [90],
  "intervalo_segundos": 30
}
```

| Chave | Efeito |
|---|---|
| `visual` | Nome de um arquivo de `src/visuals`, sem o `.ps1`. O submenu "Visual" grava aqui. |
| `amarelo_acima_de` / `vermelho_acima_de` | Limites de cor, em % da janela de 5h. Abaixo do amarelo, a cor é verde. O slider do submenu "Cores" grava aqui. |
| `aviso_acima_de` | Lista de % que disparam uma notificação, uma vez por janela de 5h. Lista vazia desliga o aviso. O submenu "Aviso" grava aqui. |
| `intervalo_segundos` | De quanto em quanto tempo o ícone relê o cache. O submenu "Intervalo" grava aqui. |

Mudanças pelo menu valem na hora. Mudanças feitas direto no arquivo valem no ciclo seguinte, sem reiniciar.

## Como funciona

```
Claude Code ──(JSON via stdin)──> src/statusline.py ──> ~/.usage-tray/usage/claude.json <──(a cada 30s)── src/tray.ps1 ──> ícone
```

O Claude Code manda ao status line um JSON com o bloco `rate_limits`. O status line traduz esse bloco para o formato de cache do projeto, e o ícone lê o cache. Esse formato é um contrato documentado em [`docs/usage-cache.md`](docs/usage-cache.md): qualquer fonte de uso que grave nele aparece no ícone. Por isso o dado só se atualiza enquanto há uma sessão do Claude Code aberta. Com tudo fechado, o ícone mostra a última leitura, e o tooltip diz há quanto tempo ela foi feita.

## Contribuir

Veja o [`CONTRIBUTING.md`](CONTRIBUTING.md). Criar um visual novo é o jeito mais fácil de começar.

## Licença

[MIT](LICENSE).
