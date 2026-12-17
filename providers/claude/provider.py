"""Provider do Claude Code (push): o status line traduz o JSON da sessao, e o install grava o statusLine."""
import json
import os
import shutil

from providers.base import PUSH, Provider
from providers.usage_cache import Window

# Chaves do rate_limits do Claude Code, da janela principal para a secundaria, com a duracao em segundos.
CLAUDE_WINDOWS = (("five_hour", 5 * 3600), ("seven_day", 7 * 86400))
# Um statusLine cujo comando contem esta marca pertence ao usage-tray.
MARK = "usage-tray"


class ClaudeProvider(Provider):
    id = "claude"
    mode = PUSH

    def read(self, raw=None):
        try:
            limits = json.loads(raw or "").get("rate_limits")
        except (ValueError, AttributeError):
            return []
        if not isinstance(limits, dict):
            return []
        return [w for w in (_window(limits, key, seconds) for key, seconds in CLAUDE_WINDOWS) if w]

    def preflight(self, ctx):
        path = _settings_path(ctx)
        try:
            current = _load(path).get("statusLine")
        except ValueError:
            return "O {} nao e um JSON valido. Corrija e rode de novo.".format(path)
        if isinstance(current, dict) and MARK not in str(current.get("command", "")):
            return ("Ja existe um statusLine em {}:\n  {}\n"
                    "O instalador nao sobrescreve. Peca ao Claude Code para instalar seguindo o "
                    "docs/INSTALL-PROMPT.md, que integra os dois.").format(path, current.get("command"))
        return None

    def install(self, ctx):
        path = _settings_path(ctx)
        script = os.path.join(ctx.package_dir, "providers", "claude", "statusline.py").replace("\\", "/")
        command = '{} "{}"'.format("python" if os.name == "nt" else "python3", script)
        data = _load(path)
        data["statusLine"] = {"type": "command", "command": command, "padding": 0}
        _save(path, data)
        return "statusLine: " + command

    def uninstall(self, ctx):
        path = _settings_path(ctx)
        data = _load(path)
        current = data.get("statusLine")
        if not isinstance(current, dict) or MARK not in str(current.get("command", "")):
            return None
        del data["statusLine"]
        _save(path, data)
        return "statusLine removido do settings.json."


def _window(limits, key, seconds):
    src = limits.get(key)
    try:
        return Window(id=key, window_seconds=seconds, used_percentage=src["used_percentage"], resets_at=int(src["resets_at"]))
    except (TypeError, KeyError, ValueError):
        return None


def _settings_path(ctx):
    return os.path.join(ctx.claude_dir, "settings.json")


def _load(path):
    """Le o settings.json; ausente vira {}. JSON invalido levanta ValueError."""
    if not os.path.exists(path):
        return {}
    with open(path, encoding="utf-8-sig") as f:
        data = json.load(f)
    if not isinstance(data, dict):
        raise ValueError("settings.json nao e um objeto")
    return data


def _save(path, data):
    """Grava o settings.json preservando as demais chaves, com backup em .bak-usage-tray."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if os.path.exists(path):
        shutil.copy2(path, path + ".bak-usage-tray")
    with open(path + ".tmp", "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
    os.replace(path + ".tmp", path)
