"""Providers de uso: cada um le uma ferramenta e devolve janelas do contrato (docs/usage-cache.md)."""


def all_providers():
    """Providers registrados, na ordem em que as telas os mostram."""
    from providers.claude.provider import ClaudeProvider
    from providers.codex.provider import CodexProvider
    return [ClaudeProvider(), CodexProvider()]
