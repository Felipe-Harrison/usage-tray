"""Grava ou remove a chave statusLine do settings.json do Claude Code: settings_edit.py <arquivo> set|remove; o comando vem de USAGE_TRAY_COMMAND."""
import json
import os
import sys

path, action = sys.argv[1], sys.argv[2]
with open(path, encoding="utf-8") as f:
    data = json.load(f)
if action == "set":
    data["statusLine"] = {"type": "command", "command": os.environ["USAGE_TRAY_COMMAND"], "padding": 0}
else:
    data.pop("statusLine", None)
with open(path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
