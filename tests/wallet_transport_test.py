"""Run from the Godot project root. Uses only an ephemeral loopback fixture."""

import base64
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import socket
import subprocess
from tempfile import TemporaryDirectory
import threading
import time

COOKIE = "fixture:private-transport-marker"
AUTH = base64.b64encode(COOKIE.encode()).decode()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_POST(self):
        request = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        assert self.headers.get("Authorization") == f"Basic {AUTH}"
        assert request["method"] == "getblockchaininfo"
        assert request["params"] == []
        if self.server.scenario == "timeout":
            time.sleep(9)
            return
        if self.server.scenario == "wrong-network":
            payload = json.dumps({"error": None,
                                  "result": {"chain": "main"}, "id": request["id"]}).encode()
        elif self.server.scenario == "malformed":
            payload = b'{"broken":'
        else:
            payload = json.dumps({"error": None, "result": {}, "id": "wrong-id"}).encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)


def run_case(port, status, label):
    with TemporaryDirectory() as directory:
        folder = Path(directory)
        cookie = folder / "cookie"
        cookie.write_text(COOKIE)
        cookie.chmod(0o600)
        env = {
            **os.environ, "ZBW_TEST_DATA_DIR": directory, "ZCASH_RPC_PORT": str(port),
            "ZCASH_RPC_COOKIE_FILE": str(cookie), "ZBW_TEST_RPC_STATUS": status,
        }
        result = subprocess.run(
            ["godot", "--headless", "--log-file", str(folder / "godot.log"),
             "-s", "tests/wallet_receipt_test.gd"],
            env=env, capture_output=True, text=True, timeout=14, check=False,
        )
        output = result.stdout + result.stderr
        log = (folder / "godot.log").read_text()
        assert COOKIE not in output + log and AUTH not in output + log, "RPC credential leaked"
        assert result.returncode == 0, output
        print(f"PASS {label} and no credential in output")


def main():
    for scenario, expected in (("malformed", "error"), ("wrong-id", "error"),
                               ("wrong-network", "wrong_network"), ("timeout", "offline")):
        with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
            server.scenario = scenario
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                run_case(server.server_port, expected, scenario)
            finally:
                server.shutdown()

    with socket.socket() as closed_port:
        # Reserve a port without listening to avoid a race with another process.
        closed_port.bind(("127.0.0.1", 0))
        run_case(closed_port.getsockname()[1], "offline", "connection refused")


if __name__ == "__main__":
    main()
