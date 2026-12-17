"""Status line do Claude Code: grava os limites de uso num cache lido pelo ícone da bandeja, sem imprimir nada."""
import json
import os
import sys
import time

DATA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "data")
os.makedirs(DATA, exist_ok=True)

raw = sys.stdin.read()
try:
    data = json.loads(raw)
except ValueError:
    data = {}

with open(os.path.join(DATA, "raw-last.json"), "w", encoding="utf-8") as f:
    f.write(raw)

limits = data.get("rate_limits") or {}
if limits:
    cache = {"updated_at": int(time.time()), "rate_limits": limits}
    tmp = os.path.join(DATA, "usage-cache.json.tmp")
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(cache, f)
    os.replace(tmp, os.path.join(DATA, "usage-cache.json"))

