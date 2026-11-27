# Zenoh topology simulation

Runs the robot's Zenoh setup on one machine: the three robot PCs and one remote
VPN client as containers, each with the IP it has on the robot. It uses the
repo's own `network/zenoh/*.json5` files and `docker/*_profile_docker.bash`
profiles (in zenoh mode), mounted read-only, so it tests the real configuration.

```bash
./run_test.bash          # build, run the checks, tear down
./run_test.bash --keep   # leave it running to poke around
docker compose down      # when done
```

| Container | Plays | Network |
|---|---|---|
| `control`, `embedded`, `vision`, `client` | the PC: holds its network namespace | `robot_lan` 10.24.15.0/24, `vpn` 10.0.0.0/24 |
| `*_router` | the `zenoh_router` compose service on that PC | shares the PC's namespace |
| `lidar` | QT128 driver on control: 3.2 MB `PointCloud2` at 10 Hz, reliable | control |
| `joint_states` | xbot2 on embedded: 100 Hz `JointState` | embedded |
| `*_shell` | a terminal on that PC, for probes | shares the PC's namespace |

On `control`, the `vpn` interface is renamed to `wg0`, so the `wg0` rules in
`router-control.json5` apply as on the robot. WireGuard itself is not simulated.

What `run_test.bash` checks:

1. The routers form the intended mesh: emb↔vis, emb↔ctl, vis↔ctl, cli↔ctl.
2. The remote client sees the robot's topics.
3. embedded → vision traffic flows over the direct link.
4. A second lidar subscriber on vision adds no traffic on its LAN interface.
5. The lidar reaches vision at 10 Hz, and the VPN client at 1 Hz (downsampling on `wg0`).
6. After a control router restart, the running lidar node and the client router reconnect.

Both networks are internal bridges with no address on the host
(`inhibit_ipv4`): they add no host routes, so they don't interfere with a live
VPN connection to the real robot on the same subnets.

A shell on a simulated PC, with the zenoh environment loaded:

```bash
docker compose exec vision_shell /sim-entrypoint.bash node bash
ros2 topic hz /lidar_points
```

Not covered: WireGuard, the CycloneDDS mode, real-time behaviour, and the ZED and
xbot2 images.
