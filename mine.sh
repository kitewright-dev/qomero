#!/usr/bin/env bash
# Qomero one-command miner for Linux (x86_64 / aarch64, Ubuntu 24.04 or newer Debian-based).
#   curl -fsSLo mine.sh https://raw.githubusercontent.com/kitewright-dev/qomero/main/mine.sh
#   bash mine.sh <your Qo... address> [threads]
# No address yet?  bash mine.sh --wallet    (creates one, then run again with the address)
# Every miner is also a full node: the chain lives on the miners' disks, no central server.
set -euo pipefail
REPO=kitewright-dev/qomero
RAW=${QOMERO_RAW:-https://raw.githubusercontent.com/$REPO/main}
HOME_DIR=${QOMERO_HOME:-$HOME/.qomero}
BIN=$HOME_DIR/bin
RPC=http://127.0.0.1:31561
P2P_PORT=31560

case "$(uname -m)" in
  x86_64)  ASSET=qomero-linux-x86_64.tar.gz;  TAG=linux-x86_64-latest ;;
  aarch64) ASSET=qomero-linux-aarch64.tar.gz; TAG=arm64-latest ;;
  *) echo "unsupported CPU: $(uname -m)"; exit 1 ;;
esac

install_deps() {
  command -v apt-get >/dev/null || { echo "needs a Debian/Ubuntu system (apt)"; exit 1; }
  local SUDO=""; [ "$(id -u)" = 0 ] || SUDO=sudo
  $SUDO apt-get update -qq
  local BOOST='^libboost-(chrono|date-time|filesystem|locale|program-options|regex|serialization|system|thread)1\.83\.0(t64)?$'
  $SUDO apt-get install -y -qq curl ca-certificates $(apt-cache search --names-only "$BOOST" | cut -d' ' -f1)
  for p in libssl3t64 libzmq5 libunbound8 libsodium23 libunwind8 libreadline8t64 libhidapi-libusb0 libpgm-5.3-0t64 libusb-1.0-0 libexpat1 liblzma5; do
    $SUDO apt-get install -y -qq "$p" >/dev/null 2>&1 || true
  done
}

install_bin() {
  mkdir -p "$BIN"; local tmp; tmp=$(mktemp -d)
  local URL=https://github.com/$REPO/releases/download/$TAG
  curl -fL -o "$tmp/b.tgz" "$URL/$ASSET"
  curl -fL -o "$tmp/b.sha" "$URL/$ASSET.sha256"
  (cd "$tmp" && echo "$(cut -d' ' -f1 b.sha)  b.tgz" | sha256sum -c -)
  tar xzf "$tmp/b.tgz" -C "$tmp" && cp "$tmp"/qomero/* "$BIN"/ && chmod +x "$BIN"/*
  rm -rf "$tmp"
  if ldd "$BIN/qomerod" | grep -q "not found"; then install_deps; fi
  if ldd "$BIN/qomerod" | grep "not found"; then echo "missing libraries above"; exit 1; fi
}

# (plain if: inside a && / || list, set -e is silently disabled and install errors would be swallowed)
if [ ! -x "$BIN/qomerod" ] || [ "${QOMERO_UPDATE:-0}" = 1 ]; then install_bin; fi

if [ "${1:-}" = "--wallet" ]; then
  echo "Creating a wallet. WRITE DOWN THE 25 SEED WORDS — they are the only backup."
  exec "$BIN/qomero-wallet-cli" --generate-new-wallet "$HOME_DIR/wallet" --mnemonic-language English
fi
ADDR=${1:-}; [[ "$ADDR" == Qo* ]] || { echo "usage: bash mine.sh <Qo... address> [threads]   (or: bash mine.sh --wallet)"; exit 1; }
THREADS=${2:-$(( $(nproc) > 1 ? $(nproc) - 1 : 1 ))}

# Peers: the public list in the repo (anyone with a reachable node can add theirs by PR)
reachable_peers() {
  curl -fsS "$RAW/seeds.txt" 2>/dev/null | sed 's/#.*//' | tr -d ' \r' | grep -E '.+:[0-9]+$' | while read -r hp; do
    timeout 4 bash -c "</dev/tcp/${hp%:*}/${hp##*:}" 2>/dev/null && echo "$hp"
  done || true
}

start_mining() {  # retries until the node counts as synchronized (BUSY while syncing)
  while kill -0 "$1" 2>/dev/null; do
    r=$(curl -s "$RPC/start_mining" -d "{\"miner_address\":\"$ADDR\",\"threads_count\":$THREADS,\"do_background_mining\":false,\"ignore_battery\":true}" || true)
    case "$r" in *'"OK"'*) echo "mining with $THREADS threads -> $ADDR"; return 0 ;; esac
    sleep 5
  done
}

while true; do
  PEERS=$(reachable_peers)
  # --solo-start: with nobody else online the node still counts as synchronized after 2 min, so the
  # first miners can start the chain; it keeps accepting peers and syncs to any heavier chain it meets.
  ARGS=(--non-interactive --data-dir "$HOME_DIR/data" --p2p-bind-port $P2P_PORT --log-level 0 --solo-start 120)
  for p in $PEERS; do ARGS+=(--add-peer "$p"); done
  if [ -n "$PEERS" ]; then echo "joining the network via: $(echo $PEERS)"; else echo "no reachable peers yet - starting solo, will join as soon as one appears"; fi
  "$BIN/qomerod" "${ARGS[@]}" & DPID=$!
  trap 'kill $DPID 2>/dev/null; exit 0' INT TERM
  start_mining $DPID &
  # while we have no connections, re-read seeds.txt every 10 min and restart to join the network if a peer showed up
  while kill -0 $DPID 2>/dev/null; do
    sleep 600
    conns=$(curl -s "$RPC/get_info" | grep -oE '"(incoming|outgoing)_connections_count": *[0-9]+' | grep -oE '[0-9]+$' | awk '{s+=$1; n++} END{ if (n) print s; else print 1 }')
    if [ "${conns:-1}" = 0 ] && [ -n "$(reachable_peers)" ]; then echo "peer found, joining the network"; kill $DPID; break; fi
  done
  wait $DPID || true
  sleep 5
done
