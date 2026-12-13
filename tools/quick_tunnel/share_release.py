import re
import subprocess
import sys
from pathlib import Path


folder = Path(__file__).resolve().parent
orders = "--orders" in sys.argv
release = folder.parent.parent / "build" / (
    "two-device-release" if orders else "cloudflare-api-verified"
)

with subprocess.Popen(
    [sys.executable, "-u", str(folder / "serve_release.py"), str(release)],
    stdout=subprocess.PIPE,
    text=True,
    creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
) as server:
    try:
        line = server.stdout.readline()
        origin = re.match(r"http://127\.0\.0\.1:\d+", line)
        if origin is None:
            raise SystemExit("The Flutter release server could not start.")
        print(f"Local app: {origin.group()}", flush=True)
        if "--local-only" in sys.argv:
            raise SystemExit(server.wait())

        with subprocess.Popen(
            [
                "cloudflared",
                "tunnel",
                "--no-autoupdate",
                "--protocol",
                "http2",
                "--url",
                origin.group(),
            ],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            encoding="utf-8",
            errors="replace",
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        ) as tunnel:
            try:
                public_url = None
                for message in tunnel.stdout:
                    link = re.search(r"https://[a-z0-9-]+\.trycloudflare\.com", message)
                    if link:
                        public_url = link.group()
                    if public_url and "Registered tunnel connection" in message:
                        print(f"Share this URL: {public_url}/", flush=True)
                        if orders:
                            print(f"Cook dashboard: {public_url}/#/cook", flush=True)
                            print(f"Customer orders: {public_url}/#/orders", flush=True)
                            print("Use two different WhatsApp accounts. Only API kitchens appear.", flush=True)
                            from threading import Thread
                            from orders_check import check_orders

                            Thread(target=check_orders, args=(public_url,), daemon=True).start()
                        print("Keep this window open while your friends test.", flush=True)
                        public_url = None
                    if " ERR " in message or " FTL " in message:
                        print(message.rstrip(), file=sys.stderr, flush=True)
                if tunnel.wait():
                    raise SystemExit("The Cloudflare tunnel stopped.")
            finally:
                if tunnel.poll() is None:
                    tunnel.terminate()
    except KeyboardInterrupt:
        pass
    finally:
        if server.poll() is None:
            server.terminate()
