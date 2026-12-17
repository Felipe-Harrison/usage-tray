"""Status line do Claude Code: traduz o JSON da sessao para o cache de uso (docs/usage-cache.md), sem imprimir nada."""
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
from providers.claude.provider import ClaudeProvider  # noqa: E402
from providers.usage_cache import write_raw, write_usage  # noqa: E402

provider = ClaudeProvider()
raw = sys.stdin.read()
write_raw(provider.id, raw)
write_usage(provider.id, provider.read(raw))
