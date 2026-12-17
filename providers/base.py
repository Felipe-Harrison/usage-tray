"""Interface do strategy: todo provider devolve janelas do contrato; como ele le a ferramenta e com ele."""

PUSH = "push"  # a ferramenta chama o provider, como o status line do Claude Code
PULL = "pull"  # a tela pede a leitura pelo `cli.py collect`, no intervalo dela


class Provider:
    id = ""
    mode = PUSH

    def read(self, raw=None):
        """Devolve list[usage_cache.Window], da principal para a secundaria; vazia quando nao ha leitura."""
        raise NotImplementedError

    def preflight(self, ctx):
        """Devolve uma mensagem que impede a instalacao, ou None; nao altera nada."""
        return None

    def install(self, ctx):
        """Liga o provider a ferramenta e devolve uma linha para o instalador mostrar."""
        return None

    def uninstall(self, ctx):
        """Desfaz o install, sem tocar no que nao e do usage-tray."""
        return None


class InstallContext:
    """O que o instalador sabe: pasta instalada e diretorio de config do Claude Code."""

    def __init__(self, package_dir, claude_dir):
        self.package_dir = package_dir
        self.claude_dir = claude_dir
