# Zenoh middleware (rmw_zenoh)

Optional replacement for CycloneDDS as the robot's ROS 2 middleware. It is off by
default: the switch is `KYON_RMW` in [`network/rmw.bash`](../rmw.bash).

What it fixes compared to CycloneDDS with unicast peers:

- **One copy per host, not per subscriber.** Each PC runs one Zenoh router; every
  node is a client of its local router. A sample crosses each LAN link at most once
  and is fanned out locally. Two `/lidar_points` subscribers on the Orin cost one
  copy on the wire.
- **Slow readers do not stall writers.** Best-effort and keep-last publishers use
  Zenoh's *drop* congestion control: a full link queue drops samples for that link
  only.
- **No bridges, no multicast.** Remote clients run their own router that links to
  kyon-control over the VPN; there is no `zenoh-bridge-ros2dds` and no DDS domain
  isolation trick.
- **One place to police external traffic.** Every external client (WAN *and* Wi-Fi)
  arrives on `wg0`, so the downsampling rules in `router-control.json5` cap what they
  can pull (e.g. `/lidar_points` at 1 Hz) without affecting the robot PCs.

## Topology

```
          WAN clients                        Wi-Fi clients (10.24.15.x)
               │                                       │
        WireGuard (UDP 51820)          WireGuard to 10.24.15.102:51820
               │                        (AllowedIPs = 10.0.0.0/24 only)
               └──────────────────┬────────────────────┘
                     router ↔ router, tcp/10.0.0.1:7447 (arrives on wg0)
                                  ▼
 ┌──────────────────────── kyon-control 10.24.15.102 ────────────────────────┐
 │ zenoh_router  listen tcp/0.0.0.0:7447   downsampling on wg0               │
 │   ▲ local nodes: hesai driver, imu, loco, bag, gui server                 │
 └─────┬───────────────────────────────────────────────────────────┬─────────┘
       │ eno2                                                      │ eno2
 ┌─────┴──────── amax-kyon-iit 10.24.15.100 ──┐       ┌────────────┴─ kyon-orin 10.24.15.101 ─┐
 │ zenoh_router  listen 127.0.0.1             │       │ zenoh_router  listen 127.0.0.1, .101  │
 │               connect .101, .102           │──────►│               connect .102            │
 │   ▲ local nodes: xbot2, ecat-side          │ direct│   ▲ local nodes: lio, zed, rtsp       │
 └────────────────────────────────────────────┘  link └───────────────────────────────────────┘
```

Each link is opened from one end only (embedded → vision, embedded → control,
vision → control, client → control). Routers retry their links, so boot order does
not matter. "Direct link" means embedded ↔ vision traffic does not go through the
control router.

| File | Used by | Role |
|---|---|---|
| `router-control.json5` | `zenoh_router` in `docker/kyon-noble-ros2/compose.yml` | hub, external entry point |
| `router-embedded.json5` | `zenoh_router` in `docker/kyon-noble-ros2-xeno/compose.yml` | embedded PC |
| `router-vision.json5` | `zenoh_router` in `docker/kyon-noble-ros2-jetpack-r36.5/compose.yml` | vision PC |
| `router-client.json5` | `zenoh_router_client` in `docker/kyon-noble-ros2/compose.yml` | remote client |
| `session-local.json5` | every ROS 2 node (via `ZENOH_SESSION_CONFIG_URI`) | client of the local router |

The files only list the keys we change; everything else is the Zenoh library default.

## Switching the robot to Zenoh

rmw_zenoh and CycloneDDS do not talk to each other: **all robot PCs and all clients
must switch together.**

1. Rebuild the images (they now install `ros-jazzy-rmw-zenoh-cpp`).
2. Set `KYON_RMW=${KYON_RMW:-zenoh}` in `network/rmw.bash` and pull it on every PC
   and client.
3. On kyon-control, stop the bridge (it also uses port 7447) and start the router:
   ```bash
   cd docker/kyon-noble-ros2
   docker compose stop zenoh_bridge_server
   docker compose up -d zenoh_router
   ```
4. Start the router on the other two PCs:
   ```bash
   cd docker/kyon-noble-ros2-xeno && docker compose up -d zenoh_router          # embedded
   cd docker/kyon-noble-ros2-jetpack-r36.5 && docker compose up -d zenoh_router  # vision
   ```
5. Restart every ROS 2 process and open new container shells: the middleware is read
   from the profile when a shell starts. Containers whose entrypoint is a ROS 2
   process (`xbot2_gui_server`, `diagnostics_aggregator`) must be restarted.
6. On clients, `kyon_connect` now starts `zenoh_router_client` instead of the bridge.
   Client nodes use `ROS_DOMAIN_ID=0`, the robot's domain.

To go back, set the default to `cyclone`, stop the `zenoh_router*` services, and
start the bridges again.

## Verifying

```bash
# routers see each other (on any robot PC, inside a container)
ros2 node list                         # nodes from all three PCs
ros2 topic hz /xbotcore/joint_states   # from the Orin: embedded → vision direct link

# one copy per host: watch eno1 on the Orin while adding a second subscriber
nload eno1                             # bandwidth must not double

# downsampling: from a VPN client
ros2 topic hz /lidar_points            # ≈ 1 Hz
```

## Local simulation

`test/zenoh-sim/` runs this topology on one machine with these exact files; see
its README. Run `test/zenoh-sim/run_test.bash` after changing anything here.

## Known limits

- **ZED container.** `zed_ros2_jazzy_container` is third-party and not built from this
  repo. It needs rmw_zenoh installed (and this repo's profile sourced) before the
  ZED nodes join a Zenoh graph.
- **Latency.** Every message takes one extra hop through the local router. Measure
  the 1 kHz `/xbotcore/*` topics before relying on Zenoh for control.
- **Config schema.** Checked against rmw_zenoh 0.2.13 (Jazzy). The `downsampling`
  keys have changed between Zenoh releases (`messages` is required in this one).
  Re-check them when rmw_zenoh is upgraded: an invalid key makes the router refuse
  to start.
- **Shared memory.** Not enabled. Zenoh SHM between nodes and their local router
  would also remove the loopback copy; it needs `transport.shared_memory` in both
  configs and a shared `/dev/shm` (`ipc: host`) across the containers.
- **Exposure.** The vision router listens on the LAN, so a Wi-Fi client could
  connect to it directly and bypass the `wg0` rules. Add an `access_control` block
  if that matters.
