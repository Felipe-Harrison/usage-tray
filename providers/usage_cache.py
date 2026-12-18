"""Contrato do cache de uso (docs/usage-cache.md): pasta de estado, formato e escrita atomica."""
import json
import os
import tempfile
import time
from dataclasses import asdict, dataclass

SCHEMA = 1


@dataclass
class Window:
    """Uma janela de limite; os campos sao os do contrato."""
    id: str
    window_seconds: int
    used_percentage: float
    resets_at: int


def state_dir():
    return os.environ.get("USAGE_TRAY_HOME") or os.path.join(os.path.expanduser("~"), ".usage-tray")


def _write_atomic(path, text):
    directory = os.path.dirname(path)
    os.makedirs(directory, exist_ok=True)
    temp = tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=directory, delete=False)
    try:
        with temp:
            temp.write(text)
        os.replace(temp.name, path)
    finally:
        if os.path.exists(temp.name):
            os.unlink(temp.name)


def write_raw(provider, text):
    _write_atomic(os.path.join(state_dir(), "raw", provider + ".json"), text)


def write_usage(provider, windows):
    """Grava usage/<provider>.json com as janelas da principal para a secundaria; sem janelas, nao grava."""
    if not windows:
        return
    usage = {"schema": SCHEMA, "provider": provider, "updated_at": int(time.time()),
             "windows": [asdict(w) for w in windows]}
    _write_atomic(os.path.join(state_dir(), "usage", provider + ".json"), json.dumps(usage))
