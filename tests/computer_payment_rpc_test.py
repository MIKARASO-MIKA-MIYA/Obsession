"""Exercise the PC payment UI using only a temporary localhost RPC fixture."""

import argparse
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import threading
import time


ADDRESS = "utest1" + "a" * 90
TXID = "7" * 64
DETAIL = {"category": "receive", "pool": "ironwood", "vout": 0,
          "address": ADDRESS, "amount": 0.001}


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_POST(self):
        request = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        method = request["method"]
        self.server.calls.append(method)
        result = None
        error = None
        if method == "getblockchaininfo":
            result = {"chain": "test", "blocks": 200, "headers": 200,
                      "initialblockdownload": False, "bestblockhash": "1" * 64,
                      "time": int(time.time())}
        elif method == "getnewaddress":
            result = ADDRESS
        elif method == "listtransactions":
            result = [DETAIL | {"txid": TXID, "confirmations": self.server.threshold - 1}]
        elif method == "gettransaction" and request["params"] == [TXID]:
            count = self.server.calls.count("gettransaction")
            result = {"txid": TXID, "confirmations": self.server.threshold - 1 if count == 1 else self.server.threshold,
                      "blockhash": "2" * 64, "details": [DETAIL]}
        elif method == "getbalance":
            result = 0.001
        else:
            error = {"code": -32601, "message": "Fixture only supports read and address RPC"}
        payload = json.dumps({"id": request["id"], "result": result, "error": error}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)


def run_fixture(godot, demo_threshold=None):
    with TemporaryDirectory() as directory, ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        folder = Path(directory)
        cookie = folder / "fixture.cookie"
        cookie.write_text("fixture:computer-ui-test", encoding="ascii")
        server.calls = []
        server.threshold = demo_threshold if demo_threshold is not None else 10
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            env = {**os.environ, "ZBW_TEST_DATA_DIR": directory, "ZBW_PC_RPC_FIXTURE": "1",
                   "ZBW_PC_FIXTURE_THRESHOLD": str(server.threshold), "ZCASH_RPC_COOKIE_FILE": str(cookie),
                   "ZCASH_RPC_PORT": str(server.server_port)}
            env.pop("ZCASH_MIN_CONFIRMATIONS", None)
            if demo_threshold is not None:
                env["ZCASH_MIN_CONFIRMATIONS"] = str(demo_threshold)
            result = subprocess.run([godot, "--headless", "--path", str(Path(__file__).resolve().parents[1]),
                                     "-s", "tests/computer_payment_test.gd"], env=env,
                                    capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=90)
            print(result.stdout)
            if result.stderr:
                print(result.stderr)
            assert result.returncode == 0, "Computer payment fixture failed"
            assert server.calls.count("getnewaddress") == 1, server.calls
            assert all(method in {"getblockchaininfo", "getnewaddress", "listtransactions", "gettransaction", "getbalance"}
                       for method in server.calls), server.calls
            print(f"PASS threshold {server.threshold}, one address request, read-only checks and no send RPC")
        finally:
            server.shutdown()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    args = parser.parse_args()
    run_fixture(args.godot)
    run_fixture(args.godot, 3)


if __name__ == "__main__":
    main()
