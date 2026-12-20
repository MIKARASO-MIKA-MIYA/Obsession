# Obsession

Zcash Build Weekend Kazakhstan 2026 · Games & Entertainment

## 1. Team

TODO: Confirm the submission roster and each member’s role.

### Existing work and AI assistance

The submission builds on the repository’s earlier prototype and RC2. The [release notes](docs/reports/release-candidate/SUMMARY.md) and [Stage 06.1 notes](docs/reports/stage-06-1/SUMMARY.md) describe prior work. Codex assisted with code, tests, documentation, and the original procedural music. The RC2 report identifies ImageGen as the source of the three finished commission illustrations. TODO: Confirm the event-window contribution breakdown and the remaining asset-level AI attribution. See [asset credits](ASSETS.md).

## 2. Project Description

Obsession is a Russian-language 2D narrative game about an artist facing overdue rent. In the first chapter, the player explores the apartment, accepts an illustration commission, paints it, and submits it for approval. A Testnet payout is optional. The phone’s Privacy Monitor explores which transaction details are visible to a wallet holder and to someone looking at public chain data.

## 3. Zcash Integration

The local Testnet wallet issues a Unified Address for an approved commission. The game checks the receiving address, a supported shielded pool, the exact amount in zatoshi, and at least 10 confirmations in a regular profile. It records the confirmed TXID in a local receipt journal and rejects crediting the same TXID to another request. A confirmed journal entry can restore the game’s `PAID` state after a restart. The receipt journal stores payment metadata and omits memos. The operator sends the payout from a separate wallet. [Receipt tests](tests/wallet_receipt_test.gd) · [Recovery test](tests/final_recovery_test.gd) · [Operator guide](docs/reports/stage-04/SUMMARY.md)

Zcash shielded outputs protect the recipient and transferred amount from public chain inspection. The public chain can still expose the TXID, block and timing information, and any transparent components of a mixed transaction. The operator receives the order’s address and amount when the player shares the request. The receiving wallet and the local game profile can expose the assigned address, amount, TXID, and confirmation status. Screenshots, shared requests, and anyone with access to the profile can link those details. The local RPC service is trusted. The game reads its cookie from an external file and sends RPC to `127.0.0.1`. The Privacy Monitor can open public evidence in the system browser when the player explicitly clicks the source.

The Privacy Monitor compares wallet information against the bundled public Testnet snapshot for the same TXID. It labels the sources and the snapshot date, and explicitly indicates when the selected TXID has no snapshot. The role comparison is illustrative. The [RC2 payout report](docs/reports/release-candidate/SUMMARY.md#zcash) records a 100,000-zatoshi Ironwood receipt credited at 10 confirmations. Additional historical Testnet readback is recorded in [the regression log](docs/reports/art-redesign/evidence/regression/testnet-readonly.txt).

## 4. Installation

Install Godot 4.8 Stable and obtain the repository. Run these two commands from the project root to import the assets and launch without Zcash. Leave `ZCASH_RPC_COOKIE_FILE` and `ZCASH_RPC_PORT` unset for offline play.

```bash
godot --headless --path . --import
godot --path .
```

## 5. Running the Project

1. Start **Новая игра**. Read the phone messages and inspect the rent notice in the hallway and the refrigerator in the kitchen.
2. Approach the computer in the workroom and press **E**. Open the **Север** browser and choose **Obsidian Arts** → **Найти заказ** → **Подробнее** → **Принять заказ**.
3. Close the computer with **Esc**, approach the easel, and press **E**. Hold the left mouse button and follow the highlighted stroke path.
4. Return to the computer to submit the painting and read the client’s response. After the client approves the painting, approach the front door to end the chapter. You can finish while the wallet is offline. At the door you can also choose to end the chapter without an approved painting. The ending reflects whether an approved work has a confirmed payout.

Use **A/D** or the arrow keys to move, **E** to interact, **Enter** to advance dialogue, **P** for the phone, **Q** for tasks, **M** for the map, and **Esc** to close an interface or skip the intro.

For the live path, connect a synced `zecd` Testnet wallet and keep its cookie outside the repository. After client approval, issue a payout request from the order page, share it with the operator, and check the receipt on the computer or phone. [Node and wallet setup](docs/reports/stage-01/SUMMARY.md)

```bash
ZCASH_RPC_COOKIE_FILE=/absolute/path/to/testnet-wallet/.cookie \
  ZCASH_RPC_PORT=18232 godot --path .
```

The normal game profile uses 10 confirmations. For an isolated demo or test profile selected with `ZBW_TEST_DATA_DIR`, use `ZCASH_MIN_CONFIRMATIONS` to select an integer from 1 to 1000 when creating a request. The default is 10, including for invalid values. Existing requests retain their original threshold. Use the normal profile and 10 confirmations for real wallet payout verification.

## 6. Testing

On Linux with Godot 4.8, Python 3.10 or newer, and a desktop session or `xvfb-run`, run:

```bash
tests/run_all.sh
```

The runner imports the project and creates temporary profiles and logs. The functional drawing and desktop input tests use a real display. The art redesign test checks playback through a native audio driver. Use `tests/run_all.sh --headless` for the display-free checks, including public privacy at a fresh start. Loopback fixtures cover RPC failures and the PC payment flow. The tests do not require a wallet or funds.

Manual live tests require an isolated synced Testnet wallet and previously recorded payouts. See the [Testnet and operator guide](docs/reports/stage-04/SUMMARY.md) and [graphical verification](docs/reports/final/GRAPHICAL_TESTS.md).

## 7. Project Limitations

- The client’s approval is simulated. The chapter contains the apartment and workroom. The office, city centre, and functional calls are absent.
- The game uses Testnet. The UI issues receiving addresses and checks receipts. Sending requires the operator’s separate Testnet wallet. Viewing keys are outside the current implementation.
- The public snapshot is static. The role comparison uses hard-coded illustrations. Display mode hides wallet address and amount on screen. The disclosure choice simulates sharing and does not transmit a statement.
- Progress and the receipt journal are local files. A local user with filesystem access can read or alter them. A screenshot can capture any payment information shown on screen.
