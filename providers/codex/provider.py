"""Consulta os limites do plano autenticado no Codex CLI."""
import json
import math
import os
import queue
import shutil
import subprocess
import threading
import time
from pathlib import Path

from providers.base import PULL, Provider
from providers.usage_cache import Window


class CodexProvider(Provider):
    id = "codex"
    mode = PULL

    def read(self, raw=None):
        try:
            result = _read_limits() if raw is None else json.loads(raw)
        except (OSError, ValueError, queue.Empty):
            return []
        if not isinstance(result, dict):
            return []
        buckets = result.get("rateLimitsByLimitId")
        limits = buckets.get("codex") if isinstance(buckets, dict) else None
        if not isinstance(limits, dict):
            limits = result.get("rateLimits")
        if not isinstance(limits, dict):
            return []
        windows = [_window(key, limits.get(key)) for key in ("primary", "secondary")]
        return [window for window in windows if window is not None]


def _window(key, data):
    if not isinstance(data, dict):
        return None
    duration = data.get("windowDurationMins")
    used = data.get("usedPercent")
    reset = data.get("resetsAt")
    if type(duration) is not int or duration <= 0:
        return None
    if type(reset) is not int or not 0 <= reset <= 253402300799:
        return None
    if type(used) not in (int, float) or used < 0 or used > 1e308 or not math.isfinite(used):
        return None
    return Window(key, duration * 60, used, reset)


def _executable():
    if os.name != "nt":
        return shutil.which("codex")
    executable = shutil.which("codex.exe")
    if executable:
        return executable

    # O shim npm roda Node, que por sua vez roda o binario. Execute o binario
    # direto para que encerrar a consulta tambem encerre o app-server.
    shim = shutil.which("codex.cmd")
    if not shim:
        return None
    package = Path(shim).parent / "node_modules" / "@openai" / "codex"
    architecture = (os.environ.get("PROCESSOR_ARCHITEW6432") or
                    os.environ.get("PROCESSOR_ARCHITECTURE", "")).lower()
    arch = "arm64" if architecture == "arm64" else "x64"
    target = "aarch64" if arch == "arm64" else "x86_64"
    vendor_dirs = (
        package / "node_modules" / "@openai" / ("codex-win32-" + arch) / "vendor",
        package / "vendor",
    )
    for vendor in vendor_dirs:
        root = vendor / (target + "-pc-windows-msvc")
        for directory in ("bin", "codex"):
            executable = root / directory / "codex.exe"
            if executable.is_file():
                return str(executable)
    return None


def _read_limits():
    executable = _executable()
    if not executable:
        return None
    with subprocess.Popen(
        [executable, "app-server"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL, text=True, encoding="utf-8", errors="replace",
        creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
    ) as process:
        lines = queue.Queue()
        reader = threading.Thread(target=_read_lines, args=(process.stdout, lines), daemon=True)
        reader.start()
        deadline = time.monotonic() + 10
        try:
            _send(process, {"id": 1, "method": "initialize", "params": {
                "clientInfo": {"name": "usage_tray", "title": "Usage Tray", "version": "1.0.0"},
            }})
            if _response(lines, 1, deadline) is None:
                return None
            _send(process, {"method": "initialized"})
            _send(process, {"id": 2, "method": "account/rateLimits/read"})
            return _response(lines, 2, deadline)
        finally:
            process.kill()
            reader.join()


def _read_lines(stream, lines):
    try:
        for line in stream:
            lines.put(line)
    finally:
        lines.put(None)


def _send(process, message):
    process.stdin.write(json.dumps(message) + "\n")
    process.stdin.flush()


def _response(lines, request_id, deadline):
    while time.monotonic() < deadline:
        line = lines.get(timeout=max(0, deadline - time.monotonic()))
        if line is None:
            return None
        try:
            message = json.loads(line)
        except ValueError:
            continue
        if isinstance(message, dict) and message.get("id") == request_id:
            return message.get("result")
    return None
