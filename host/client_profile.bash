_KYON_CLIENT_PROFILE_SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"

# ssh aliases
alias ssh_embedded='ssh embedded@10.24.15.100'
alias ssh_control='ssh kyon@10.24.15.102'
alias ssh_vision='ssh kyon@10.24.15.101'

# enable ros2 alias to login into docker container
source $_KYON_CLIENT_PROFILE_SCRIPT_DIR/../docker/kyon-noble-ros2/setup.sh

# specific ros domain id for clients to avoid any overlap with the local ros2 network
export ROS_DOMAIN_ID=42

# configure ros automatic discovery range to localhost only, to avoid any overlap with the robot's lan
export ROS_AUTOMATIC_DISCOVERY_RANGE=LOCALHOST

# config path
export CONFIG_PATH_DOCKER=docker/client_profile_docker.bash

# connect to the robot's vpn via wireguard
function kyon_connect_wg() {
    $_KYON_CLIENT_PROFILE_SCRIPT_DIR/../network/wg/connect-wg.bash "$@"
}

# start the zenoh link to the robot: the rmw_zenoh router in zenoh mode,
# the ros2dds bridge in cyclone mode (see network/rmw.bash)
function kyon_connect_zenoh() {
    source $_KYON_CLIENT_PROFILE_SCRIPT_DIR/../network/rmw.bash
    cd $_KYON_CLIENT_PROFILE_SCRIPT_DIR/../docker/kyon-noble-ros2
    if [ "$KYON_RMW" = "zenoh" ]; then
        docker compose stop zenoh_bridge_client
        docker compose up -d zenoh_router_client
    else
        docker compose stop zenoh_router_client
        docker compose up -d zenoh_bridge_client
    fi
    cd -
}

# do it all
function kyon_connect() {
    kyon_connect_wg "$@"
    kyon_connect_zenoh
}
