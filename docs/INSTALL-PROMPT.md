# Prompt de instalação para o Claude Code

Cole o texto abaixo no Claude Code, numa sessão aberta na pasta onde você extraiu o pacote.

---

Instale o ícone de uso do Claude Code na bandeja do Windows a partir dos arquivos desta pasta. Leia o `README.md` e o `CONTRIBUTING.md` antes de começar.

1. Descubra o diretório de config do Claude Code: `CLAUDE_CONFIG_DIR`, ou `%USERPROFILE%\.claude` se a variável não existir.
2. Rode `powershell -NoProfile -ExecutionPolicy Bypass -File bin\install.ps1` nesta pasta e mostre a saída.
3. Se o instalador recusar porque já existe um `statusLine` no `settings.json`, não apague o status line atual. Integre os dois:
   - O nosso status line só precisa receber o JSON pelo stdin e gravar `%USERPROFILE%\.usage-tray\usage\claude.json`. A saída dele não importa.
   - Mostre ao usuário o `statusLine` atual e proponha uma destas opções, sem aplicar antes do aval:
     a. Se o status line atual for um script que dá para editar, acrescente nele a tradução do bloco `rate_limits` do JSON de entrada para `%USERPROFILE%\.usage-tray\usage\claude.json`, no formato do `docs/usage-cache.md`, com escrita atômica (grava um `.tmp` e renomeia). Use o `src/statusline.py` como referência.
     b. Ou crie um wrapper que recebe o stdin, repassa o mesmo conteúdo para o `src/statusline.py` (ou o `.ps1`) e para o comando antigo, e imprime só a saída do comando antigo.
   - Depois da integração, rode `bin\install.ps1` de novo. O instalador aceita um `statusLine` cujo comando contém `usage-tray`. Se a opção escolhida mantém o comando antigo no `statusLine`, não rode o instalador: copie `install.cmd`, `README.md`, `CONTRIBUTING.md`, `LICENSE`, `bin`, `src`, `docs` e `config\tray.default.json` para `<config>/usage-tray`, crie o atalho `Usage Tray.lnk` na pasta Inicializar apontando para `wscript.exe "<config>\usage-tray\bin\start-tray.vbs"` e rode esse `.vbs`.
4. Confira:
   - Existe o processo `powershell.exe` com `usage-tray\src\tray.ps1` na linha de comando.
   - O arquivo `%USERPROFILE%\.usage-tray\usage\claude.json` aparece depois da próxima interação na sessão. Se não aparecer, abra o `%USERPROFILE%\.usage-tray\raw\claude.json` e confirme se ele tem `rate_limits`. Versões antigas do Claude Code não mandam esse campo: nesse caso, atualize o Claude Code.
5. Diga ao usuário que o ícone pode estar na área de ícones ocultos (a seta ^ perto do relógio) e que dá para arrastá-lo para a barra.
