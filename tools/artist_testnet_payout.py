"""Operator console for a single free Testnet artist payout, with durable deduplication."""

import argparse
import base64
from decimal import Decimal
import fcntl
import json
import os
from pathlib import Path
import re
import tempfile
import time
import urllib.error
import urllib.request

ZATOSHI = Decimal(100_000_000)
# Reserve more than the two-action ZIP-317 minimum for the demo wallet.
# zecd chooses inputs and the final fee independently at send time.
FEE_RESERVE_ZAT = 100_000
ORDER_AMOUNTS = {"mountains": 100_000, "city": 200_000, "emotion": 300_000}
MAX_RPC_BYTES = 1024 * 1024


class PayoutError(Exception):
    pass


class LocalRPCOnly(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, response, status, message, headers, new_url):
        return None


class Wallet:
    def __init__(self, directory, port):
        self.cookie = directory / ".cookie"
        self.endpoint = f"http://127.0.0.1:{port}/"
        self.http = urllib.request.build_opener(urllib.request.ProxyHandler({}), LocalRPCOnly())

    def call(self, method, *params):
        try:
            cookie = base64.b64encode(self.cookie.read_bytes().strip()).decode("ascii")
            payload = json.dumps(dict(jsonrpc="1.0", id="artist-testnet", method=method, params=params))
            request = urllib.request.Request(self.endpoint, payload.encode(), {
                "Authorization": "Basic " + cookie, "Content-Type": "application/json",
            })
            with self.http.open(request, timeout=45) as response:
                if response.status != 200:
                    raise PayoutError(f"{method}: unexpected HTTP response")
                body = response.read(MAX_RPC_BYTES + 1)
            if len(body) > MAX_RPC_BYTES:
                raise PayoutError(f"{method}: RPC response too large")
            reply = json.loads(body, parse_float=Decimal)
            if not isinstance(reply, dict) or reply.get("id") != "artist-testnet" or reply.get("error") is not None:
                raise PayoutError(f"{method}: RPC rejected the request")
            return reply["result"]
        except (ValueError, TypeError, KeyError, OSError, UnicodeError) as error:
            raise PayoutError(f"{method}: RPC response unavailable") from error

    def require_testnet(self):
        status = self.call("getblockchaininfo")
        if not isinstance(status, dict) or status.get("chain") != "test":
            raise PayoutError("Testnet required")
        blocks, headers = status.get("blocks"), status.get("headers")
        stamp = status.get("time")
        if (status.get("initialblockdownload") is not False or type(blocks) is not int
                or type(headers) is not int or blocks != headers or blocks <= 0
                or type(stamp) is not int or not -7200 <= time.time() - stamp <= 3600
                or not is_txid(status.get("bestblockhash"))):
            raise PayoutError("Wallet is not synchronized")


def is_txid(value):
    return isinstance(value, str) and bool(re.fullmatch(r"[0-9a-f]{64}", value))


def zatoshi(value):
    if type(value) not in (int, Decimal):
        raise PayoutError("Expected a numeric wallet amount")
    scaled = Decimal(value) * ZATOSHI
    if not scaled.is_finite() or scaled != scaled.to_integral_value() or abs(scaled) > 21_000_000 * ZATOSHI:
        raise PayoutError("Invalid wallet amount")
    return int(scaled)


def load_request(path):
    request = json.loads(path.read_text())
    key, address, amount = (request[field] for field in ("request_id", "address", "amount_zat"))
    match = re.fullmatch(r"art-(mountains|city|emotion)-[0-9a-f]{32}", key)
    if not match or type(amount) is not int or ORDER_AMOUNTS[match[1]] != amount:
        raise PayoutError("Unknown order ID or amount")
    if not re.fullmatch(r"utest1[0-9a-z]{20,200}", address):
        raise PayoutError("Expected a Testnet Unified Address")
    return key, address, amount


def durable_write(path, records):
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, prefix=".payout-", delete=False) as out:
        temp = Path(out.name)
        try:
            json.dump(records, out, indent=2)
            out.flush()
            os.fsync(out.fileno())
            os.replace(temp, path)
            directory = os.open(path.parent, os.O_RDONLY | os.O_DIRECTORY)
            try:
                os.fsync(directory)
            finally:
                os.close(directory)
        finally:
            temp.unlink(missing_ok=True)


def candidate_transactions(receiver, address, amount):
    candidates = set()
    for skip in range(0, 1000, 100):
        page = receiver.call("listtransactions", "*", 100, skip)
        for row in page:
            if (row.get("address") == address and row.get("category") == "receive"
                    and row.get("pool") in ("orchard", "ironwood", "sapling") and is_txid(row.get("txid"))):
                candidates.add(row["txid"])
        if len(page) < 100:
            break
    matching = []
    for txid in sorted(candidates):
        tx = receiver.call("gettransaction", txid)
        total = sum(zatoshi(row["amount"]) for row in tx["details"]
                    if row.get("address") == address and row.get("category") == "receive"
                    and row.get("pool") in ("orchard", "ironwood", "sapling"))
        if tx.get("txid") == txid and total == amount and tx.get("confirmations", -1) >= 0:
            matching.append(tx)
    return matching


def require_funds(sender, amount):
    if zatoshi(sender.call("getbalance")) < amount + FEE_RESERVE_ZAT:
        raise PayoutError("Insufficient spendable TAZ for payment and fee reserve")


def run(args):
    key, address, amount = load_request(args.request)
    args.journal.mkdir(mode=0o700, parents=True, exist_ok=True)
    if args.journal.stat().st_mode & 0o077:
        raise PayoutError("Use a private payout journal directory (0700)")
    path = args.journal / "payouts.json"
    sender = Wallet(args.sender, args.sender_port)
    receiver = Wallet(args.receiver, args.receiver_port)
    with (args.journal / "payout.lock").open("a", encoding="utf-8") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        records = json.loads(path.read_text()) if path.exists() else {}
        previous = records.get(key)
        if previous and (previous["address"] != address or previous["amount_zat"] != amount):
            raise PayoutError("Request differs from stored attempt")
        if args.operation == "send":
            if previous or any(row["address"] == address for row in records.values()):
                raise PayoutError("Payment already recorded or uncertain. Use reconcile; no retry")
            if args.confirm != key:
                raise PayoutError("Confirm with --confirm and the full request ID")
        receiver.require_testnet()
        if receiver.call("getaddressinfo", address).get("ismine") is not True:
            raise PayoutError("Address does not belong to the receiving Testnet wallet")
        matching = candidate_transactions(receiver, address, amount)
        if len(matching) > 1:
            raise PayoutError("Ambiguous history; inspect both wallets")
        if matching:
            tx = matching[0]
            if previous and previous.get("txid", tx["txid"]) != tx["txid"]:
                raise PayoutError("Conflicting TXID; inspect both wallets")
            records[key] = {"address": address, "amount_zat": amount, "txid": tx["txid"]}
            durable_write(path, records)
            print(f"existing {tx['txid']} confirmations={tx['confirmations']} amount_zat={amount}")
            return
        if args.operation == "reconcile":
            raise PayoutError("No matching receipt visible yet; no payment was sent")
        if args.sender_port == args.receiver_port:
            raise PayoutError("Use two separate Testnet wallets")
        sender.require_testnet()
        require_funds(sender, amount)
        print(f"Testnet · request={key} · amount_zat={amount} · fee_reserve_zat={FEE_RESERVE_ZAT}", flush=True)
        records[key] = {"address": address, "amount_zat": amount, "status": "uncertain"}
        durable_write(path, records)
        # If this call or persistence fails, the durable marker prohibits automatic replay.
        txid = sender.call("sendtoaddress", address, float(Decimal(amount) / ZATOSHI))
        if not is_txid(txid):
            raise PayoutError("Uncertain send result; inspect and reconcile")
        records[key]["txid"] = txid
        records[key]["status"] = "sent"
        durable_write(path, records)
        print(f"sent TXID={txid} amount_zat={amount}")
        tx = sender.call("gettransaction", txid)
        if tx.get("fee") is not None:
            print(f"fee_zat={abs(zatoshi(tx['fee']))}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation", choices=("send", "reconcile"))
    parser.add_argument("request", type=Path, help="Public request metadata exported by game or test")
    parser.add_argument("--journal", type=Path, required=True)
    parser.add_argument("--sender", type=Path, required=True)
    parser.add_argument("--sender-port", type=int, default=18232)
    parser.add_argument("--receiver", type=Path, required=True)
    parser.add_argument("--receiver-port", type=int, default=18234)
    parser.add_argument("--confirm")
    args = parser.parse_args()
    os.umask(0o077)
    if not all(1 <= port <= 65535 for port in (args.sender_port, args.receiver_port)):
        parser.error("RPC port out of range")
    try:
        if args.journal.resolve().is_relative_to(Path(__file__).resolve().parents[1]):
            raise PayoutError("Keep the operator journal outside the repository")
        run(args)
    except PayoutError as error:
        parser.exit(1, f"{error}\n")
    except (ValueError, TypeError, KeyError, OSError):
        parser.exit(1, "Local payout files invalid or unavailable\n")


if __name__ == "__main__":
    main()
