<p align="center"><img src="assets/qomero-logo-256.png" alt="Qomero" width="200"></p>

<h1 align="center">Qomero (QMR)</h1>
<p align="center"><b>Private, CPU-mineable digital cash for everyone, on any network, on any device.</b></p>

---

## Contents

1. [What is Qomero?](#what-is-qomero)
2. [Status](#status)
3. [Properties at a glance](#properties-at-a-glance)
4. [Technical specification](#technical-specification)
5. [Getting started](#getting-started)
6. [Building from source](#building-from-source)
7. [Running a node](#running-a-node)
8. [Wallets](#wallets)
9. [Mining](#mining)
10. [Networks and ports](#networks-and-ports)
11. [Repository layout](#repository-layout)
12. [Roadmap](#roadmap)
13. [Contributing](#contributing)
14. [Security](#security)
15. [Acknowledgements](#acknowledgements)
16. [License](#license)
17. [Disclaimer](#disclaimer)

## What is Qomero?

Qomero is a peer-to-peer digital currency that is private by default. Transactions hide the sender, the receiver and the amount, and anyone with a CPU can take part in securing the network. It is a fork of [Monero](https://github.com/monero-project/monero) (CryptoNote, RingCT and RandomX) with its own chain, its own proof-of-work domain and its own monetary policy.

The project has three goals:

* **Fair distribution.** There is no premine, no founder reward and no development fund. The genesis reward is paid to a provably unspendable key.
* **Open participation.** Mining uses RandomX, which is designed for general-purpose CPUs. A modern phone can run a full node and mine on a test network.
* **Resilience.** The software must keep working on slow, filtered and unreliable networks. See the [roadmap](#roadmap) for what is built and what is still design work.

## Status

Qomero is **pre-launch, experimental and unaudited**. There is no mainnet yet.

| Area | State |
|---|---|
| Consensus changes (supply, emission, difficulty, genesis, hard-fork table, RandomX salt, address prefixes) | Implemented. Difficulty algorithm verified by simulation. **Not independently reviewed** |
| Build and smoke test on x86-64 and ARM64 (real RandomX mining on testnet) | Run in public CI on every push. See the Actions tab. Anything not green is not verified |
| Public testnet, seed nodes, block explorer | Not available yet |
| GUI wallet branding, Windows and macOS builds | Not done |
| Network-layer censorship resistance | Design stage only. Not implemented |
| Unit tests ported to Qomero parameters | Not done. `tests/` is not built |
| Mainnet | Not scheduled |

## Properties at a glance

| Property | Value |
|---|---|
| Privacy | Stealth addresses, ring signatures and RingCT confidential amounts (inherited from Monero) |
| Proof of work | RandomX with a Qomero-specific Argon2 salt. Not compatible with Monero pools or hardware |
| Block time | 60 seconds |
| Difficulty algorithm | LWMA-1 (N = 60) |
| Main emission | 30,000,000 QMR |
| Tail emission | 0.1 QMR per minute after the main emission |
| Premine | None |
| Decimals | 11 |

`QMR` is a **placeholder ticker** and is not final.

## Technical specification

| Parameter | Value |
|---|---|
| Maximum main supply | 30,000,000 QMR (`MONEY_SUPPLY`), 11 decimal places |
| Block reward | `(supply - already mined) >> 21` per block. Half of the main supply is mined in about 2.77 years |
| Tail emission | 0.1 QMR per minute once the curve is exhausted |
| Genesis reward | 14.30511474609 QMR, paid to a nothing-up-my-sleeve key that nobody can spend (see `genesis.py`) |
| Target block time | 60 seconds |
| Difficulty | LWMA-1, N = 60, fixed starting difficulty for the first blocks, future time limit of 10 minutes |
| Hard fork schedule | Genesis is version 1, every later block uses the current protocol (version 16) |
| Proof of work | RandomX, salt `QomeroRX\x01` |
| Address prefixes | Mainnet `Qo...`, testnet `co...`, stagenet `do...` |
| Default data directory | `~/.qomero` |
| Config file and log | `qomero.conf` and `qomero.log` inside the data directory |
| Inherited from Monero | Cryptography, transaction format, wallet code, networking stack. All Monero checkpoints, seed nodes and update DNS records are removed |

The complete parameter table with rationale is in [QOMERO_README.md](QOMERO_README.md).

## Getting started

### On Android (Termux)

CI builds and smoke-tests a native ARM64 binary. The setup script installs an Ubuntu environment inside Termux and downloads that binary.

1. Install **Termux** and **Termux:API** from F-Droid.
2. Run:
   ```
   pkg install -y curl && curl -fsSLo qomero-setup.sh https://raw.githubusercontent.com/kitewright-dev/qomero/main/termux/setup.sh && bash qomero-setup.sh
   ```
3. Create a testnet wallet and note its address:
   ```
   qomero-wallet-cli --testnet
   ```
4. Start a node and mine only while the phone is cool and sufficiently charged:
   ```
   qomero-guard --address <your testnet address>
   ```

A phone with at least 4 GB of RAM is recommended. RandomX is slow on phones, so this is meant for development and testing.

### On Linux

Build from source as described below. Prebuilt binaries are attached to the `arm64-latest` pre-release and to the CI artifacts of each run.

## Building from source

The build is verified in CI on Ubuntu 22.04 (x86-64) and Ubuntu 24.04 (ARM64).

Install the dependencies:

```
sudo apt-get update
sudo apt-get install -y build-essential cmake pkg-config ccache libboost-all-dev libssl-dev \
  libzmq3-dev libunbound-dev libsodium-dev libunwind8-dev liblzma-dev libreadline-dev \
  libexpat1-dev libpgm-dev libhidapi-dev libusb-1.0-0-dev libudev-dev python3
```

Clone and build:

```
git clone --recursive https://github.com/kitewright-dev/qomero.git
cd qomero
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTS=OFF -DBUILD_GUI_DEPS=OFF \
  -DUSE_DEVICE_TREZOR=OFF -DARCH=x86-64
cmake --build build -j"$(nproc)" --target daemon simplewallet wallet_rpc_server
```

Use `-DARCH=armv8-a` on ARM64 so that the binary runs on any ARM64 CPU, not only the one it was built on. Binaries are written to `build/bin/`. Their file names still carry the upstream names (`monerod`, `monero-wallet-cli`, `monero-wallet-rpc`). The release packages rename them to `qomerod`, `qomero-wallet-cli` and `qomero-wallet-rpc`.

Run the end-to-end smoke test (mines real blocks on a local testnet and checks genesis, emission, difficulty and address prefixes):

```
python3 ci/smoke_test.py build/bin
```

macOS and Windows builds are not verified yet. See the open issues.

## Running a node

Start a testnet node:

```
qomerod --testnet
```

Useful options:

| Option | Meaning |
|---|---|
| `--testnet`, `--stagenet` | Select the network. Mainnet is the default |
| `--data-dir <path>` | Where the blockchain is stored |
| `--prune-blockchain` | Store a pruned chain to save disk space |
| `--non-interactive` | Run without the console, for services |
| `--rpc-bind-port <port>` | Change the RPC port |
| `--offline` | Do not connect to peers |

There are no seed nodes yet. To connect two nodes by hand, use `--add-peer <ip>:<p2p port>` on one of them.

## Wallets

* `qomero-wallet-cli` is the interactive command-line wallet.
* `qomero-wallet-rpc` exposes the wallet over JSON-RPC for services and bots.

Back up your seed phrase offline. Anyone who has it controls the funds. Use the testnet while the software is experimental.

## Mining

### One command (Linux x86_64 / ARM64)

```
curl -fsSLo mine.sh https://raw.githubusercontent.com/kitewright-dev/qomero/main/mine.sh
bash mine.sh --wallet              # first time only: create a wallet, save the 25 seed words
bash mine.sh <your Qo... address>  # download, verify, sync and mine
```

`mine.sh` downloads the CI-built binaries (sha256-checked), joins the network through the peers in [`seeds.txt`](seeds.txt), and starts mining. There is no central server: every miner is a full node and keeps a copy of the chain. If no peer is reachable it mines solo and joins the network as soon as one appears. If your node is reachable from the internet (TCP 31560 open), add it to `seeds.txt` by pull request so others can find the network.

### Manually

Mining is built into the daemon:

```
qomerod --testnet --start-mining <your testnet address> --mining-threads 2
```

Choose a thread count below your number of cores so the device stays responsive. On phones, prefer `qomero-guard` (installed by the Termux setup script, source in `termux/qomero-guard.py`), which pauses mining when the battery temperature is high or the charge is low. Qomero uses its own RandomX salt, so XMR miners and pools cannot be pointed at it.

## Networks and ports

| Network | Address prefix | P2P | RPC | ZMQ |
|---|---|---|---|---|
| Mainnet | `Qo...` | 31560 | 31561 | 31562 |
| Testnet | `co...` | 32560 | 32561 | 32562 |
| Stagenet | `do...` | 33560 | 33561 | 33562 |

## Repository layout

| Path | Contents |
|---|---|
| `src/` | Daemon, wallet, core library and consensus code |
| `external/` | Vendored dependencies, including RandomX |
| `ci/` | The end-to-end smoke test |
| `.github/workflows/` | x86-64 and ARM64 build and test pipelines |
| `termux/` | Android setup script and the thermal-aware miner wrapper |
| `genesis.py` | Reproducible generation of the unspendable genesis transaction |
| `qomero_patch.py` | The consensus-parameter patch applied on top of Monero v0.18.4.4 |
| `docs/` | Protocol and developer documentation inherited from upstream |
| `assets/` | Logos |

## Roadmap

1. **Public testnet.** Seed nodes, a faucet and a block explorer.
2. **Independent review.** An external review of the difficulty algorithm, the emission schedule and the genesis construction.
3. **Censorship resistance.** Pluggable transports for P2P and RPC, and bridge nodes.
4. **Wallets.** A GUI wallet and an Android wallet under the Qomero brand.
5. **Binaries.** Reproducible Windows, macOS and Linux builds, plus renamed build targets.
6. **Launch.** A private launch tag for the genesis block, published commit and binary hashes, seed nodes, checkpoints and guidance for high confirmation counts. Young CPU chains are exposed to 51% attacks and rented hashrate.

## Contributing

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md), then pick an issue labelled `good first issue` or `help wanted`. Running a testnet node and reporting what breaks is also a real contribution.

## Security

Do not report vulnerabilities in public issues. Use the repository's private security advisory feature instead. Until the consensus code has been independently reviewed, assume that undiscovered flaws exist.

## Acknowledgements

Qomero builds on the work of the [Monero Project](https://github.com/monero-project/monero), the [RandomX](https://github.com/tevador/RandomX) authors and the LWMA difficulty algorithm by zawy12. Their code and research make this project possible.

## License

Qomero is released under the same terms as the upstream code it is derived from. See [LICENSE](LICENSE).

## Disclaimer

This software is experimental and provided without warranty. It is not an investment, and nothing in this repository is financial advice or a promise of value.
