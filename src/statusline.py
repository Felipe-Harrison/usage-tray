"""Status line do Claude Code: traduz o rate_limits para o cache de uso (docs/usage-cache.md), sem imprimir nada."""
import json
import sys

sys.dont_write_bytecode = True
from usage_cache import Window, write_raw, write_usage  # noqa: E402

PROVIDER = "claude"
# Chaves do rate_limits do Claude Code, da janela principal para a secundaria, com a duracao em segundos.
CLAUDE_WINDOWS = (("five_hour", 5 * 3600), ("seven_day", 7 * 86400))


def to_window(limits, key, seconds):
    src = limits.get(key)
    try:
        return Window(id=key, window_seconds=seconds, used_percentage=src["used_percentage"], resets_at=int(src["resets_at"]))
    except (TypeError, KeyError, ValueError):
        return None


raw = sys.stdin.read()
write_raw(PROVIDER, raw)
try:
    limits = json.loads(raw).get("rate_limits")
except (ValueError, AttributeError):
    limits = None
if not isinstance(limits, dict):
    limits = {}

write_usage(PROVIDER, [w for w in (to_window(limits, k, s) for k, s in CLAUDE_WINDOWS) if w])
