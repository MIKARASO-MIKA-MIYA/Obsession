"""Fault injection at the operator payout boundary. No network connections."""

from argparse import Namespace
from decimal import Decimal
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from tools import artist_testnet_payout as payout


class PayoutTests(unittest.TestCase):
    def setUp(self):
        self.temp = TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.key = "art-mountains-" + "a" * 32
        self.address = "utest1" + "a" * 60
        self.txid = "a" * 64
        self.request = self.root / "request.json"
        self.request.write_text(json.dumps({"request_id": self.key, "address": self.address, "amount_zat": 100_000}))
        self.args = Namespace(request=self.request, journal=self.root / "journal", sender=self.root / "sender",
                              receiver=self.root / "receiver", sender_port=18232, receiver_port=18234,
                              operation="send", confirm=self.key)
        self.history = []
        self.network = "test"
        self.amount = Decimal("0.1")
        self.sent = 0
        self.crash = False

    def call(self, wallet, method, *params):
        if method == "getblockchaininfo":
            return dict(chain=self.network, blocks=200, headers=200, initialblockdownload=False,
                        bestblockhash="b" * 64, time=int(payout.time.time()))
        if method == "getaddressinfo":
            return {"ismine": True}
        if method == "getbalance":
            return self.amount
        if method == "listtransactions":
            return self.history
        if method == "gettransaction":
            return {"txid": self.txid, "confirmations": 10, "details": self.history, "fee": Decimal("-0.0001")}
        if method == "sendtoaddress":
            self.sent += 1
            if self.crash:
                raise SystemExit("interrupted after submit")
            return self.txid
        self.fail(method)

    def invoke(self):
        def wallet_call(wallet, method, *params):
            return self.call(wallet, method, *params)
        with patch.object(payout.Wallet, "call", wallet_call):
            payout.run(self.args)

    def test_no_confirmation_no_attempt(self):
        self.args.confirm = None
        with self.assertRaisesRegex(payout.PayoutError, "Confirm"):
            self.invoke()
        self.assertFalse((self.args.journal / "payouts.json").exists())
        self.assertEqual(self.sent, 0)

    def test_mainnet_rejected(self):
        self.network = "main"
        with self.assertRaisesRegex(payout.PayoutError, "Testnet"):
            self.invoke()
        self.assertEqual(self.sent, 0)

    def test_operator_never_follows_rpc_redirects(self):
        handler = payout.LocalRPCOnly()
        self.assertIsNone(handler.redirect_request(None, None, 302, "", {}, "https://example.com/"))
        self.assertIsNone(handler.redirect_request(None, None, 307, "", {}, "http://127.0.0.1:9/"))

    def test_insufficient_funds(self):
        self.amount = Decimal("0.001")
        with self.assertRaisesRegex(payout.PayoutError, "Insufficient"):
            self.invoke()
        self.assertEqual(self.sent, 0)

    def test_duplicate_after_success(self):
        self.invoke()
        with self.assertRaisesRegex(payout.PayoutError, "already"):
            self.invoke()
        self.assertEqual(self.sent, 1)

    def test_crash_after_send_recovers_without_resend(self):
        self.crash = True
        with self.assertRaises(SystemExit):
            self.invoke()
        with self.assertRaisesRegex(payout.PayoutError, "uncertain"):
            self.invoke()
        self.args.operation = "reconcile"
        with self.assertRaisesRegex(payout.PayoutError, "No matching"):
            self.invoke()
        self.history = [dict(txid=self.txid, amount=Decimal("0.001"), address=self.address,
                             pool="ironwood", category="receive")]
        self.invoke()
        saved = json.loads((self.args.journal / "payouts.json").read_text())
        self.assertEqual(saved[self.key]["txid"], self.txid)
        self.assertEqual(self.sent, 1)


if __name__ == "__main__":
    unittest.main()
