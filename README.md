# Obsession

**A narrative game about freelance art, digital payments, and financial privacy.**

<p>
  <img src="https://img.shields.io/badge/team-Astralis-263238" alt="Team Astralis" />
  <img src="https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.8" />
  <img src="https://img.shields.io/badge/languages-English%20%7C%20Russian-52616B" alt="English and Russian" />
  <img src="https://img.shields.io/badge/Zcash-Testnet-F4B728" alt="Zcash Testnet" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-4E9A51" alt="MIT License" /></a>
</p>

**Zcash Build Weekend Kazakhstan 2026 · Games & Entertainment**

## 1. Team

**Team Astralis**

| Team member | Role |
| --- | --- |
| Kabyken Zhanibek | Game developer, contributing to the implementation of Obsession. |
| Ashimzhan Shapagat | Narrative writer, shaping the story and writing the in-game dialogue. |
| Madiuli Adil | Game developer, contributing to the implementation of Obsession. |
| Mikaraso | Narrative writer and game developer, contributing to the story, dialogue, and implementation. |

### Existing work and AI assistance

The submission builds on the repository’s earlier prototype and RC2. Codex assisted with code, tests, documentation, and the original procedural music. The RC2 report identifies ImageGen as the source of the three finished commission illustrations. The breakdown of contributions during the event and some asset credits remain unconfirmed. [Release notes](docs/reports/release-candidate/SUMMARY.md) · [Stage 06.1 notes](docs/reports/stage-06-1/SUMMARY.md) · [Asset credits](ASSETS.md)

## 2. Project Description

- **Problem.** It can be hard to tell what a digital payment reveals to the recipient, the sender, and a public observer. Obsession illustrates those differences through an artist’s commission and payout.
- **Audience.** Narrative game players and people exploring Zcash payment privacy for the first time. The full first chapter is available in English and Russian.
- **How it works.** After losing his job, an artist returns to freelance illustration. In the first chapter, the player explores the apartment, accepts one of three commissions, traces brush paths at the easel, and submits the finished work. A simulated client approves the illustration. An optional Zcash Testnet payout connects the order to the phone’s Privacy Monitor.

### Screenshots

The following frames are from the current English demo.

| Main menu | Apartment |
|:---:|:---:|
| ![Obsession main menu](docs/screenshots/readme/menu.jpg) | ![The artist's apartment](docs/screenshots/readme/apartment.jpg) |

| Commission details | Painting at the easel |
|:---:|:---:|
| ![Mountain Landscape commission in Obsidian Arts](docs/screenshots/readme/commission.jpg) | ![The player painting Mountain Landscape](docs/screenshots/readme/painting.jpg) |

| Shielded Testnet example |
|:---:|
| ![Privacy Monitor showing a shielded Testnet example](docs/screenshots/readme/shielded-transfer.jpg) |

## 3. Zcash Integration

The Godot game connects to a local `zecd` Testnet wallet through JSON-RPC over loopback. After client approval, the wallet issues a Unified Address with an Orchard receiver. The game checks the receiving address, a supported shielded pool, the exact amount in zatoshi, and at least 10 confirmations in a regular profile. It records the confirmed TXID in a local receipt journal and rejects crediting the same TXID to another request. A confirmed journal entry can restore the game’s `PAID` state after a restart. The receipt journal stores payment metadata and omits memos. A separate Testnet wallet sends the payout. [Receipt tests](tests/wallet_receipt_test.gd) · [Recovery test](tests/final_recovery_test.gd) · [Operator guide](docs/reports/stage-04/SUMMARY.md)

Zcash shielded outputs protect the recipient and transferred amount from public chain inspection. The public chain can still expose the TXID, block and timing information, and any transparent components of a mixed transaction. The operator receives the order’s address and amount when the player shares the request. The receiving wallet and the local game profile can expose the assigned address, amount, TXID, and confirmation status. Screenshots, shared requests, and anyone with access to the profile can link those details. The local RPC service is trusted. The game reads its cookie from an external file and sends RPC to `127.0.0.1`. The Privacy Monitor can open public evidence in the system browser when the player explicitly clicks the source.

The Privacy Monitor compares wallet information against the bundled public Testnet snapshot for the same TXID. It labels the sources and the snapshot date, and explicitly indicates when the selected TXID has no snapshot. The role comparison is illustrative. The [RC2 payout report](docs/reports/release-candidate/SUMMARY.md#zcash) records a 100,000-zatoshi Ironwood receipt credited at 10 confirmations. Additional historical Testnet readback is recorded in [the regression log](docs/reports/art-redesign/evidence/regression/testnet-readonly.txt).

## 4. Installation

Install Git and [Godot 4.8 Stable](https://godotengine.org/download/). Make the Godot executable available as `godot` on your PATH or substitute its full path in the commands below. Offline play uses the engine and the assets bundled in this repository. The automated suite also uses Bash and Python 3.10 or newer. A synced `zecd` Testnet wallet is needed only for live payment verification.

```bash
git clone https://github.com/MIKARASO-MIKA-MIYA/Obsession.git
cd Obsession
godot --headless --path . --import
```

## 5. Running the Project

For the offline demo, leave `ZCASH_RPC_COOKIE_FILE` and `ZCASH_RPC_PORT` unset and launch from the repository root.

```bash
godot --path .
```

To switch to English, open **Настройки** (Settings) and select **English** under **Язык** (Language). The language is saved for future sessions and can also be changed from the pause menu.

1. Start **New Game**. Read the phone messages and inspect the rent notice in the hallway and the refrigerator in the kitchen.
2. Approach the computer in the studio and press **E**. Open the **Sever** browser and choose **Obsidian Arts** → **Find a commission** → **Details** → **Accept commission**.
3. Close the computer with **Esc**, approach the easel, and press **E**. Hold the left mouse button and follow the highlighted stroke path.
4. Return to the computer to submit the painting and read the client’s response. After the client approves the painting, approach the front door to end the chapter. You can finish while the wallet is offline. At the door you can also choose to end the chapter without an approved painting. The ending reflects whether an approved work has a confirmed payout.

Use **A/D** or the arrow keys to move, **E** to interact, **Enter** to advance dialogue, **P** for the phone, **Q** for tasks, **M** for the map, and **Esc** to close an interface or skip the intro.

To inspect public evidence offline, open the phone with **P**, select **Privacy**, choose **Observer**, and select **Public Testnet data**. Compare the transparent transaction, which has public output addresses and values, with the Ironwood example, which has no public output addresses or values in the snapshot.

For the live path, connect a synced `zecd` Testnet wallet and keep its cookie outside the repository. After client approval, issue a payout request from the order page, share it with the operator, and check the receipt on the computer or phone. [Node and wallet setup](docs/reports/stage-01/SUMMARY.md)

```bash
ZCASH_RPC_COOKIE_FILE=/absolute/path/to/testnet-wallet/.cookie \
  ZCASH_RPC_PORT=18232 godot --path .
```

The normal game profile uses 10 confirmations. For an isolated demo or test profile selected with `ZBW_TEST_DATA_DIR`, use `ZCASH_MIN_CONFIRMATIONS` to select an integer from 1 to 1000 when creating a request. The default is 10, including for invalid values. Existing requests retain their original threshold. Use the normal profile and 10 confirmations for real wallet payout verification.

## 6. Testing

On Linux with Godot 4.8 and Python 3.10 or newer, start with the headless suite from the repository root.

```bash
bash tests/run_all.sh --headless
```

The runner imports the project and prints the location of its temporary profiles and logs. A successful run ends with `Failed runs: 0`. Expected results include completing the offline chapter, showing public privacy evidence in a fresh profile, keeping a simulated payment pending below its confirmation threshold, marking it paid at the threshold, and restoring that state on reload. The headless suite requires no wallet or funds.

For graphical checks, use a desktop session or `xvfb-run` and run `bash tests/run_all.sh`. The functional drawing and desktop input tests use a display, and the art redesign test requires a native audio driver. The known graphical test issues below describe the latest documented analysis.

Manual live tests require an isolated synced Testnet wallet and previously recorded payouts. See the [Testnet and operator guide](docs/reports/stage-04/SUMMARY.md) and [graphical verification](docs/reports/final/GRAPHICAL_TESTS.md).

## 7. Project Limitations

### Incomplete features

- The client’s approval is simulated. The chapter contains the apartment and workroom. The office, city centre, and functional calls are absent.
- The game uses Testnet. The UI issues receiving addresses and checks receipts. Sending requires the operator’s separate Testnet wallet. Viewing keys are outside the current implementation.
- The public snapshot is static. The role comparison uses hard-coded illustrations. Display mode hides wallet address and amount on screen. The disclosure choice simulates sharing and does not transmit a statement.

### Known issues and constraints

- Progress and the receipt journal are local files. A local user with filesystem access can read or alter them. A screenshot can capture any payment information shown on screen.
- The graphical art redesign test still uses an outdated key sequence for the rent dialogue. The smoke test verifies the current dialogue and its two choices. The timed-order graphical test passed on an isolated rerun after an initial timeout check failed. The performance probe uses the Unix `ps` command for memory measurements. [Project context and verification results](docs/PROJECT_CONTEXT.md#проверено-при-подготовке-этого-контекста)
