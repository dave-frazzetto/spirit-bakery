#!/usr/bin/env python3
"""Card Lab on your own computer, connected to this Godot project.

    python3 tools/card_lab/serve.py [--port 8321] [--no-browser]

Cards are read from data/cards/*.tres each time the page loads. "Save to Godot" runs the project's own card importer
(addons/card_importer), first as a check and then for the cards you tick (a new card is written inactive unless its
Active box is ticked). Builds and roles are kept in tools/card_lab/design.csv. Only this computer can reach the page. GODOT overrides the Godot binary.
"""
import argparse
import hashlib
import json
import os
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import threading
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

LAB = Path(__file__).resolve().parent
PROJECT = LAB.parent.parent
DESIGN = LAB / "design.csv"
PAGES = {"/": ("index.html", "text/html"), "/index.html": ("index.html", "text/html"), "/score.js": ("score.js", "text/javascript"), "/design.csv": ("design.csv", "text/csv")}
MAX_BODY = 5_000_000
TOKEN = secrets.token_hex(16)
LOCK = threading.Lock()  # one Godot at a time


class LabError(Exception):
    pass


def find_godot():
    for path in (os.environ.get("GODOT"), "/Applications/Godot.app/Contents/MacOS/Godot", shutil.which("godot"), shutil.which("godot4")):
        if path and os.access(path, os.X_OK):
            return path
    sys.exit("Godot was not found. Set GODOT to its path and try again.")


def importer(*args):
    """Runs import_cards.gd. Its last line tells how it went (2: some rows have problems); Godot's own exit code does not,
    as it sometimes crashes while closing, after the work is done."""
    try:
        run = subprocess.run([GODOT, "--headless", "--path", str(PROJECT), "-s", "addons/card_importer/import_cards.gd", "--", *args], capture_output=True, text=True, timeout=180)
    except subprocess.TimeoutExpired:
        raise LabError("Godot did not answer within 3 minutes.")
    if not re.search(r"^CARD_IMPORT_DONE exit=[02]$", run.stdout, re.M):
        raise LabError("The card importer failed:\n" + (run.stdout + run.stderr)[-1500:])


def design_version():
    return hashlib.sha256(DESIGN.read_bytes()).hexdigest()


def export_cards():
    with LOCK, tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "cards.json"
        importer(f"--export={out}")
        return out.read_bytes()


def check(data):
    with LOCK, tempfile.TemporaryDirectory() as tmp:
        return plan(Path(tmp), data["csv"])


def plan(tmp, text):
    (tmp / "cards.csv").write_text(text, encoding="utf-8")
    importer(str(tmp / "cards.csv"), f"--json={tmp / 'plan.json'}")
    return json.loads((tmp / "plan.json").read_text(encoding="utf-8"))


def save(data):
    """Writes the ticked cards to data/cards, then the design file the page computed for what is left."""
    ids = set(data["ids"])
    with LOCK, tempfile.TemporaryDirectory() as name:
        tmp = Path(name)
        if data["design_version"] != design_version():
            raise LabError("design.csv changed on disk since this page was loaded. Reload the page: your edits are kept.")
        results = []
        if ids:
            rows = plan(tmp, data["csv"])
            bad = [r["name"] for r in rows if r["id"] in ids and r["status"] == "error"]
            if bad:
                raise LabError("Nothing was saved. These cards have problems: " + ", ".join(bad))
            skip = [r["id"] for r in rows if r["id"] not in ids]
            importer(str(tmp / "cards.csv"), "--apply", "--overwrite=" + ",".join(sorted(ids)), "--skip=" + ",".join(skip), f"--results={tmp / 'results.json'}")
            results = [r for r in json.loads((tmp / "results.json").read_text(encoding="utf-8")) if r["id"] in ids]
            failed = [f"{r['id']} ({r['reason']})" for r in results if r["action"] == "failed"]
            if failed:
                raise LabError("Some cards were not written, and design.csv was left alone: " + ", ".join(failed))
        new = DESIGN.with_suffix(".tmp")
        new.write_text(data["design"], encoding="utf-8")
        new.replace(DESIGN)
        return results


class Handler(BaseHTTPRequestHandler):
    def reply(self, code, body, kind="application/json"):
        body = body if isinstance(body, bytes) else json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", kind + "; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def allowed(self):
        # Only pages opened as localhost: another site cannot reach the project through the browser.
        if self.headers.get("Host") in HOSTS:
            return True
        self.reply(403, {"error": "Open the page as localhost."})
        return False

    def do_GET(self):
        if not self.allowed():
            return
        path = self.path.split("?")[0]
        try:
            if path == "/cards.json":
                self.reply(200, export_cards())
            elif path == "/api/info":
                self.reply(200, {"token": TOKEN, "project": PROJECT.name, "design_version": design_version()})
            elif path in PAGES:
                name, kind = PAGES[path]
                self.reply(200, (LAB / name).read_bytes(), kind)
            else:
                self.reply(404, {"error": "Not found"})
        except LabError as e:
            self.reply(500, {"error": str(e)})

    def do_POST(self):
        if not self.allowed():
            return
        action = {"/api/check": check, "/api/save": save}.get(self.path)
        size = int(self.headers.get("Content-Length") or 0)
        if action is None or size > MAX_BODY:
            return self.reply(404, {"error": "Not found"})
        if not secrets.compare_digest(self.headers.get("X-Card-Lab", ""), TOKEN):
            return self.reply(403, {"error": "The Card Lab was restarted. Reload the page: your edits are kept."})
        try:
            self.reply(200, {"result": action(json.loads(self.rfile.read(size)))})
        except LabError as e:
            self.reply(409, {"error": str(e)})
        except OSError as e:
            self.reply(500, {"error": f"Saving stopped halfway ({e}). Some cards may be written. Reload the page to see the game's values."})
        except (KeyError, TypeError, ValueError) as e:
            self.reply(400, {"error": f"Bad request: {e}"})

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Card Lab connected to this Godot project")
    parser.add_argument("--port", type=int, default=8321)
    parser.add_argument("--no-browser", action="store_true")
    options = parser.parse_args()
    GODOT = find_godot()
    HOSTS = {f"localhost:{options.port}", f"127.0.0.1:{options.port}"}
    server = ThreadingHTTPServer(("127.0.0.1", options.port), Handler)
    url = f"http://localhost:{options.port}/"
    print(f"Card Lab for {PROJECT}\n{url}   (Ctrl+C to stop)", flush=True)
    if not options.no_browser:
        webbrowser.open(url)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
