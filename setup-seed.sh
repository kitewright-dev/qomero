#!/usr/bin/env bash
# Qomero always-on seed node — Ubuntu 24.04, x86_64 or ARM64, any VPS with a public IP (1-2 GB RAM is enough).
# Relay-only: no mining (many hosts forbid it). Safe to re-run.
# Usage: sudo bash setup-seed.sh
set -euo pipefail
REPO=kitewright-dev/qomero
case "$(uname -m)" in
  x86_64)  TAG=linux-x86_64-latest; ASSET=qomero-linux-x86_64.tar.gz ;;
  aarch64) TAG=arm64-latest;        ASSET=qomero-linux-aarch64.tar.gz ;;
  *) echo "unsupported CPU: $(uname -m)"; exit 1 ;;
esac
URL=https://github.com/$REPO/releases/download/$TAG
P2P_PORT=31560
RPC_PUBLIC_PORT=31564   # restricted (read-only-ish) RPC so remote wallets can sync

[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
. /etc/os-release; [ "$VERSION_ID" = "24.04" ] || echo "warning: built for Ubuntu 24.04, you have $PRETTY_NAME"

apt-get update -qq
BOOST='^libboost-(chrono|date-time|filesystem|locale|program-options|regex|serialization|system|thread)1\.83\.0(t64)?$'
apt-get install -y -qq curl ca-certificates iptables-persistent $(apt-cache search --names-only "$BOOST" | cut -d' ' -f1)
for p in libssl3t64 libzmq5 libunbound8 libsodium23 libunwind8 libreadline8t64 libhidapi-libusb0 libpgm-5.3-0t64 libusb-1.0-0 libexpat1 liblzma5; do
  apt-get install -y -qq "$p" >/dev/null 2>&1 || echo "note: could not install $p"
done

tmp=$(mktemp -d); cd "$tmp"
curl -fL -o b.tgz "$URL/$ASSET"
curl -fL -o b.sha "$URL/$ASSET.sha256"
echo "$(cut -d' ' -f1 b.sha)  b.tgz" | sha256sum -c -
tar xzf b.tgz
install -d /opt/qomero && install -m 755 qomero/* /opt/qomero/
cd / && rm -rf "$tmp"
if ldd /opt/qomero/qomerod | grep -q "not found"; then ldd /opt/qomero/qomerod | grep "not found"; exit 1; fi

id qomero >/dev/null 2>&1 || useradd --system --home /var/lib/qomero --create-home --shell /usr/sbin/nologin qomero

cat > /etc/systemd/system/qomerod.service <<UNIT
[Unit]
Description=Qomero seed node
After=network-online.target
Wants=network-online.target

[Service]
User=qomero
ExecStart=/opt/qomero/qomerod --non-interactive --data-dir /var/lib/qomero \\
  --p2p-bind-ip 0.0.0.0 --p2p-bind-port $P2P_PORT \\
  --rpc-bind-ip 127.0.0.1 \\
  --rpc-restricted-bind-ip 0.0.0.0 --rpc-restricted-bind-port $RPC_PUBLIC_PORT \\
  --in-peers 128 --out-peers 16 --log-level 0 --solo-start 120
Restart=always
RestartSec=10
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
UNIT

# Oracle's Ubuntu image ships a REJECT rule in iptables: open our ports above it
for port in $P2P_PORT $RPC_PUBLIC_PORT; do
  iptables -C INPUT -p tcp --dport "$port" -j ACCEPT 2>/dev/null || iptables -I INPUT 1 -p tcp --dport "$port" -j ACCEPT
done
netfilter-persistent save >/dev/null

systemctl daemon-reload
systemctl enable --now qomerod
sleep 5; systemctl --no-pager --lines=5 status qomerod || true
IP=$(curl -fs https://api.ipify.org || echo "<this-server-ip>")
echo
echo "Seed node up. Miners connect with:"
echo "  qomerod --add-priority-node $IP:$P2P_PORT"
echo "If your host has a separate cloud firewall, open TCP $P2P_PORT and $RPC_PUBLIC_PORT there too."
