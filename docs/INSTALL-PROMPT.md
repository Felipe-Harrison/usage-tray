# Prompt de instalação para o Claude Code

Cole o texto abaixo no Claude Code, numa sessão aberta na pasta onde você extraiu o pacote.

---

Instale o ícone de uso do Claude Code na bandeja do Windows a partir dos arquivos desta pasta. Leia o `README.md` e o `CONTRIBUTING.md` antes de começar.

1. Descubra o diretório de config do Claude Code: `CLAUDE_CONFIG_DIR`, ou `%USERPROFILE%\.claude` se a variável não existir.
2. Rode `powershell -NoProfile -ExecutionPolicy Bypass -File platforms\windows\install.ps1` nesta pasta e mostre a saída. Se ele pedir o Python, ajude o usuário a instalar (`winget install Python.Python.3.12`) e rode de novo num terminal novo.
3. Se o instalador recusar porque já existe um `statusLine` no `settings.json`, não apague o status line atual. Integre os dois:
   - O nosso status line só precisa receber o JSON pelo stdin e gravar `%USERPROFILE%\.usage-tray\usage\claude.json`. A saída dele não importa.
   - Mostre ao usuário o `statusLine` atual e proponha uma destas opções, sem aplicar antes do aval:
     a. Se o status line atual for um script que dá para editar, acrescente nele a tradução do bloco `rate_limits` do JSON de entrada para `%USERPROFILE%\.usage-tray\usage\claude.json`, no formato do `docs/usage-cache.md`, com escrita atômica (grava um `.tmp` e renomeia). Use o `providers/claude/provider.py` (método `read`) e o `providers/usage_cache.py` como referência, ou importe-os.
     b. Ou crie um wrapper que recebe o stdin, repassa o mesmo conteúdo para o `python <config>/usage-tray/providers/claude/statusline.py` e para o comando antigo, e imprime só a saída do comando antigo.
   - Depois da integração, rode `platforms\windows\install.ps1` de novo. O instalador aceita um `statusLine` cujo comando contém `usage-tray`. Se a opção escolhida mantém o comando antigo no `statusLine`, não rode o instalador: copie `install.cmd`, `README.md`, `CONTRIBUTING.md`, `LICENSE`, `bin`, `providers`, `platforms` e `docs` para `<config>/usage-tray`, copie o `platforms\windows\config.default.json` para `%USERPROFILE%\.usage-tray\config.json` se ele não existir, crie o atalho `Usage Tray.lnk` na pasta Inicializar apontando para `wscript.exe "<config>\usage-tray\platforms\windows\start-tray.vbs"` e rode esse `.vbs`.
4. Confira:
   - Existe o processo `powershell.exe` com `usage-tray\platforms\windows\tray.ps1` na linha de comando.
   - O arquivo `%USERPROFILE%\.usage-tray\usage\claude.json` aparece depois da próxima interação na sessão. Se não aparecer, abra o `%USERPROFILE%\.usage-tray\raw\claude.json` e confirme se ele tem `rate_limits`. Versões antigas do Claude Code não mandam esse campo: nesse caso, atualize o Claude Code.
5. Diga ao usuário que o ícone pode estar na área de ícones ocultos (a seta ^ perto do relógio) e que dá para arrastá-lo para a barra.
