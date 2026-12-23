#!/usr/bin/env bash
# connect-wg.bash — register this machine as a dynamic WireGuard peer on kyon-control
# Usage:
#   ./connect-wg.bash          # connect
#   ./connect-wg.bash down     # disconnect
#
# The way to reach the server is picked automatically:
#   - this machine has a 10.24.15.x address (robot wifi/LAN): connect directly to
#     kyon-control, and do not route 10.24.15.0/24 through the VPN
#   - otherwise: connect through the robot's WAN port (kyon03-robot), and route
#     10.24.15.0/24 through the VPN
#
# If kyon03-robot cannot be resolved, set the robot's WAN IP explicitly:
#   export KYON_ROBOT_WAN_IP=<ip>

set -euo pipefail

SERVER_USER="kyon"
SERVER_WAN_HOST="${KYON_ROBOT_WAN_IP:-kyon03-robot}"
SERVER_LAN_HOST="10.24.15.102"
ROBOT_LAN_PREFIX="10.24.15"
SERVER_WG_IFACE="wg0"
SERVER_WG_ADDR="10.0.0.1"
SERVER_WG_PORT="51820"
VPN_SUBNET="10.0.0"
KEY_DIR="$HOME/.wireguard"
CONF_FILE="/tmp/wg-kyon.conf"

# ── Guards ────────────────────────────────────────────────────────────────────
for cmd in wg wg-quick ssh sshpass; do
    command -v "$cmd" &>/dev/null || { echo "Required command not found: $cmd" >&2; exit 1; }
done

# ── Detect whether this machine is already inside the robot LAN ───────────────
LOCAL_ADDRS=$(ip -4 -o addr show)
if [[ "$LOCAL_ADDRS" == *"inet ${ROBOT_LAN_PREFIX}."* ]]; then
    echo "Local ${ROBOT_LAN_PREFIX}.x address found: connecting via robot LAN/wifi"
    SERVER_HOST="$SERVER_LAN_HOST"
    ALLOWED_IPS="${VPN_SUBNET}.0/24"
else
    echo "No local ${ROBOT_LAN_PREFIX}.x address: connecting via robot WAN port"
    SERVER_HOST="$SERVER_WAN_HOST"
    ALLOWED_IPS="${VPN_SUBNET}.0/24, ${ROBOT_LAN_PREFIX}.0/24"
fi
SERVER_SSH="${SERVER_USER}@${SERVER_HOST}"

# sshpass exits silently on an unknown host key or a wrong password: explain why
explain_ssh_error() {
    case "$1" in
        5) echo "Wrong password for $SERVER_SSH." >&2 ;;
        6) echo "SSH host key of $SERVER_HOST is unknown. Run 'ssh $SERVER_SSH' once to accept it, then retry." >&2 ;;
        *) echo "Command on $SERVER_SSH failed (exit code $1)." >&2 ;;
    esac
}

# Not checked on "down", which must always be able to remove the local tunnel
if [[ "${1:-}" != "down" ]]; then
    if ! getent ahosts "$SERVER_HOST" &>/dev/null; then
        echo "Cannot resolve $SERVER_HOST. Set the robot's WAN IP and retry:" >&2
        echo "  export KYON_ROBOT_WAN_IP=<ip>" >&2
        exit 1
    fi
    if ! ssh-keygen -F "$SERVER_HOST" &>/dev/null; then
        explain_ssh_error 6
        exit 1
    fi
fi

# ── Remote password (used for SSH login and sudo -S) ─────────────────────────
read -rsp "Password for $SERVER_SSH: " REMOTE_PASS
echo
SUDO_PASS="$REMOTE_PASS"

# ── Disconnect ────────────────────────────────────────────────────────────────
if [[ -f "$CONF_FILE" ]]; then
    LOCAL_PUBKEY=$(wg pubkey < "$KEY_DIR/kyon.key")
    # Tunnel goes down first: if it was brought up via WAN and we are now on the
    # robot LAN, its 10.24.15.0/24 route would hijack the ssh connection below.
    sudo wg-quick down "$CONF_FILE"
    echo "Removing peer from server..."
    echo "$SUDO_PASS" | sshpass -p "$REMOTE_PASS" ssh "$SERVER_SSH" "sudo -S -p '' wg set $SERVER_WG_IFACE peer $LOCAL_PUBKEY remove" || {
        explain_ssh_error $?
        echo "Warning: peer not removed from server (it stays registered until the server restarts)." >&2
    }
    rm -f "$CONF_FILE"
    echo "Disconnected."
fi

if [[ "${1:-}" == "down" ]]; then
    exit 0;
fi

# ── Keypair ───────────────────────────────────────────────────────────────────
mkdir -p "$KEY_DIR"
chmod 700 "$KEY_DIR"
if [[ ! -f "$KEY_DIR/kyon.key" ]]; then
    echo "Generating WireGuard keypair in $KEY_DIR ..."
    wg genkey | tee "$KEY_DIR/kyon.key" | wg pubkey > "$KEY_DIR/kyon.pub"
    chmod 600 "$KEY_DIR/kyon.key"
    echo "  Public key: $(cat "$KEY_DIR/kyon.pub")"
fi
LOCAL_PRIVKEY=$(cat "$KEY_DIR/kyon.key")
LOCAL_PUBKEY=$(cat "$KEY_DIR/kyon.pub")

# ── Fetch server public key ───────────────────────────────────────────────────
# server.pub is world-readable (chmod 644) — no sudo needed.
echo "Connecting to $SERVER_SSH ..."
SERVER_PUBKEY=$(sshpass -p "$REMOTE_PASS" ssh "$SERVER_SSH" "cat /etc/wireguard/server.pub" | tr -d '\r') || {
    explain_ssh_error $?
    exit 1
}

# ── Pick next free VPN address (start from .10 to leave room for static peers) ─
USED_IPS=$(echo "$SUDO_PASS" | sshpass -p "$REMOTE_PASS" ssh "$SERVER_SSH" \
    "sudo -S -p '' wg show $SERVER_WG_IFACE allowed-ips 2>/dev/null \
     | awk '{print \$2}' | cut -d/ -f1" | tr -d '\r' || true)

VPN_IP=""
for i in $(seq 10 254); do
    candidate="${VPN_SUBNET}.${i}"
    if ! grep -qx "$candidate" <<< "$USED_IPS"; then
        VPN_IP="$candidate"
        break
    fi
done

[[ -n "$VPN_IP" ]] || { echo "No free VPN addresses available in ${VPN_SUBNET}.10-254" >&2; exit 1; }
echo "Assigned VPN address: $VPN_IP"

# ── Register dynamic peer on the server ──────────────────────────────────────
echo "$SUDO_PASS" | sshpass -p "$REMOTE_PASS" ssh "$SERVER_SSH" "sudo -S -p '' wg set $SERVER_WG_IFACE peer $LOCAL_PUBKEY allowed-ips ${VPN_IP}/32"
unset SUDO_PASS REMOTE_PASS
echo "Peer registered (non-persistent, cleared on server reboot)."

# ── Write local tunnel config ─────────────────────────────────────────────────
cat > "$CONF_FILE" <<EOF
[Interface]
Address    = ${VPN_IP}/24
PrivateKey = ${LOCAL_PRIVKEY}

[Peer]
PublicKey           = ${SERVER_PUBKEY}
Endpoint            = ${SERVER_HOST}:${SERVER_WG_PORT}
AllowedIPs          = ${ALLOWED_IPS}
PersistentKeepalive = 25
EOF
chmod 600 "$CONF_FILE"

# ── Bring up the tunnel ───────────────────────────────────────────────────────
sudo wg-quick up "$CONF_FILE"

echo ""
echo "Connected as $VPN_IP"
echo "  kyon-control   10.24.15.102  (${VPN_SUBNET}.1)"
echo "  amax-kyon-iit  10.24.15.100"
echo "  ed-power-board 10.24.15.200"
echo ""
echo "To disconnect:  $0 down"
