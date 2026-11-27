#!/usr/bin/env bash
# Bring up the simulated robot and check the properties the Zenoh setup is for.
# Usage: ./run_test.bash [--keep]     (--keep leaves the simulation running)
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
export LC_ALL=C

FAILED=0
pass() { echo "  PASS  $*"; }
fail() { echo "  FAIL  $*"; FAILED=1; }

# run a probe in a machine's namespace: probe <shell-service> <topic> <type> <seconds>
probe() {
    docker compose exec -T "$1" /sim-entrypoint.bash node \
        python3 /kyon_config/test/zenoh-sim/probe.py "$2" "$3" "$4" 2>/dev/null |
        sed -n 's/.*rate=\([0-9.]*\).*/\1/p'
}
# start a long-running probe in the background (an extra subscriber)
probe_bg() {
    docker compose exec -d "$1" /sim-entrypoint.bash node \
        python3 /kyon_config/test/zenoh-sim/probe.py "$2" "$3" "$4"
}
# bytes received by a machine on the robot LAN over N seconds, in MB/s
rx_rate() {
    local a b
    a=$(docker compose exec -T "$1" cat /sys/class/net/eth0/statistics/rx_bytes)
    sleep "$2"
    b=$(docker compose exec -T "$1" cat /sys/class/net/eth0/statistics/rx_bytes)
    awk -v a="$a" -v b="$b" -v t="$2" 'BEGIN { printf "%.1f", (b - a) / t / 1e6 }'
}
ge() { awk -v x="$1" -v y="$2" 'BEGIN { exit !(x >= y) }'; }
between() { awk -v x="$1" -v lo="$2" -v hi="$3" 'BEGIN { exit !(x >= lo && x <= hi) }'; }

echo "Starting simulation..."
docker compose up -d --build --wait 2>&1 | grep -iE 'error|fail' || true
sleep 5

echo "1. Router mesh"
links=$(for s in control embedded vision client; do
    docker compose exec -T "${s}_router" ss -tnH state established | awk '{print $3, $4}' | grep -v 127.0.0.1
done | grep -c ':7447')
# 4 links seen from both ends = 8 lines
[ "$links" -eq 8 ] && pass "4 router links (emb-vis, emb-ctl, vis-ctl, cli-ctl)" || fail "expected 8 link ends, got $links"

echo "2. Graph visible from the remote client"
topics=$(docker compose exec -T client_shell /sim-entrypoint.bash node ros2 topic list --no-daemon 2>/dev/null)
grep -qx /lidar_points <<<"$topics" && grep -qx /xbotcore/joint_states <<<"$topics" &&
    pass "client sees /lidar_points and /xbotcore/joint_states" || fail "client topics: $(tr '\n' ' ' <<<"$topics")"

echo "3. embedded -> vision over the direct link"
r=$(probe vision_shell /xbotcore/joint_states sensor_msgs/msg/JointState 6)
ge "${r:-0}" 80 && pass "joint_states at vision: ${r} Hz" || fail "joint_states at vision: ${r:-none} Hz"

echo "4. One copy per host: vision LAN traffic with 1 vs 2 lidar subscribers"
idle=$(rx_rate vision 3)
probe_bg vision_shell /lidar_points sensor_msgs/msg/PointCloud2 30
sleep 6; one=$(rx_rate vision 5)
probe_bg vision_shell /lidar_points sensor_msgs/msg/PointCloud2 30
sleep 6; two=$(rx_rate vision 5)
echo "        rx on vision eth0: idle ${idle} MB/s, 1 sub ${one} MB/s, 2 subs ${two} MB/s"
ge "$one" 10 || fail "1 subscriber received only ${one} MB/s"
awk -v a="$one" -v b="$two" 'BEGIN { exit !(b < 1.3 * a) }' &&
    pass "second subscriber adds no wire traffic" || fail "traffic grew from ${one} to ${two} MB/s"

echo "5. Downsampling on wg0"
v=$(probe vision_shell /lidar_points sensor_msgs/msg/PointCloud2 6)
c=$(probe client_shell /lidar_points sensor_msgs/msg/PointCloud2 12)
between "${v:-0}" 8 12 && pass "lidar at vision (eno2): ${v} Hz" || fail "lidar at vision: ${v:-none} Hz"
between "${c:-0}" 0.5 1.5 && pass "lidar at VPN client (wg0): ${c} Hz" || fail "lidar at VPN client: ${c:-none} Hz"

echo "6. Control router restart, nodes keep running"
lidar_before=$(docker inspect -f '{{.State.StartedAt}}' "$(docker compose ps -q lidar)")
docker compose restart control_router >/dev/null 2>&1
sleep 8
lidar_after=$(docker inspect -f '{{.State.StartedAt}}' "$(docker compose ps -q lidar)")
[ "$lidar_before" = "$lidar_after" ] && lidar_note="same process" || lidar_note="lidar node was restarted"
v=$(probe vision_shell /lidar_points sensor_msgs/msg/PointCloud2 6)
c=$(probe client_shell /lidar_points sensor_msgs/msg/PointCloud2 12)
r=$(probe vision_shell /xbotcore/joint_states sensor_msgs/msg/JointState 6)
ge "${v:-0}" 8 && pass "lidar node on control reconnected ($lidar_note): ${v} Hz at vision" ||
    fail "lidar at vision after restart: ${v:-none} Hz ($lidar_note)"
ge "${c:-0}" 0.5 && pass "client router reconnected: ${c} Hz" || fail "client lidar after restart: ${c:-none} Hz"
ge "${r:-0}" 80 && pass "embedded -> vision unaffected: ${r} Hz" || fail "joint_states after restart: ${r:-none} Hz"

[ "${1:-}" = "--keep" ] || docker compose down -t 2 >/dev/null 2>&1
echo
[ $FAILED -eq 0 ] && echo "ALL PASSED" || echo "SOME CHECKS FAILED"
exit $FAILED
