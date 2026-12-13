"""Read-only public checks for the two-device release on the default server."""
import json
from urllib.error import HTTPError
from urllib.request import Request, urlopen

API = "https://min-albait.onrender.com/api/v1"


def check_orders(origin):
    print(f"Checking public API at {API} ...", flush=True)
    for endpoint in ("cities", "kitchens", "orders"):
        preflight = endpoint == "orders"
        headers = {"Accept": "application/json", "Origin": origin}
        if preflight:
            headers.update({
                "Access-Control-Request-Method": "POST",
                "Access-Control-Request-Headers": "authorization,content-type",
            })
        req = Request(f"{API}/{endpoint}", headers=headers,
                      method="OPTIONS" if preflight else "GET")
        label = f"{req.method} /{endpoint}"
        try:
            with urlopen(req, timeout=30) as reply:
                if reply.headers.get("Access-Control-Allow-Origin") not in ("*", origin):
                    result = "This test link needs CORS access."
                elif preflight:
                    allowed = {h.strip().lower() for h in
                               reply.headers.get("Access-Control-Allow-Headers", "").split(",")}
                    methods = {m.strip().upper() for m in
                               reply.headers.get("Access-Control-Allow-Methods", "").split(",")}
                    if ("authorization" in allowed and allowed.intersection({"content-type", "*"})
                            and methods.intersection({"POST", "*"})):
                        result = "Browser preflight OK. No order sent."
                    else:
                        result = "Check CORS for POST, Authorization and Content-Type."
                else:
                    body = json.load(reply)
                    rows = body.get("data") if isinstance(body, dict) else body
                    if not isinstance(rows, list):
                        result = "Expected a list in data."
                    elif rows:
                        result = f"{len(rows)} returned."
                    else:
                        result = "No active city." if endpoint == "cities" else "No kitchens in the directory."
        except HTTPError as error:
            result = f"HTTP {error.code}. Check the server route."
        except (OSError, ValueError):
            result = "Unable to read the server response."
        print(f"{label} - {result}", flush=True)
