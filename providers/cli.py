"""Ponto de entrada dos providers para instaladores e telas: preflight, install, uninstall e collect."""
import argparse
import os
import sys

sys.dont_write_bytecode = True
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT)
from providers import all_providers  # noqa: E402
from providers.base import PULL, InstallContext  # noqa: E402
from providers.usage_cache import write_usage  # noqa: E402


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["preflight", "install", "uninstall", "collect"])
    parser.add_argument("--package", default=ROOT, help="pasta instalada do usage-tray")
    parser.add_argument("--claude-dir", default=os.environ.get("CLAUDE_CONFIG_DIR") or os.path.join(os.path.expanduser("~"), ".claude"))
    providers = all_providers()
    parser.add_argument("--provider", choices=[provider.id for provider in providers])
    args = parser.parse_args()
    ctx = InstallContext(os.path.abspath(args.package), args.claude_dir)
    if args.provider:
        providers = [provider for provider in providers if provider.id == args.provider]

    if args.command == "collect":
        for provider in providers:
            if provider.mode == PULL:
                write_usage(provider.id, provider.read())
        return 0

    if args.command == "preflight":
        problems = [msg for msg in (p.preflight(ctx) for p in providers) if msg]
        print("\n".join(problems))
        return 1 if problems else 0

    for provider in providers:
        try:
            msg = getattr(provider, args.command)(ctx)
        except (OSError, ValueError) as e:
            print("{}: falha no {}: {}".format(provider.id, args.command, e))
            return 1
        if msg:
            print(msg)
    return 0


sys.exit(main())
