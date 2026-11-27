#!/bin/bash
# machine           hold the network namespace of one simulated PC
# router            run rmw_zenohd with $ZENOH_ROUTER_CONFIG_URI
# node <cmd...>     run cmd with the repo's docker profile $PROFILE in zenoh mode
# <cmd...>          run cmd as is
source /opt/ros/jazzy/setup.bash

case "$1" in
machine)
    if [ -n "$RENAME_TO_WG0" ]; then
        # the VPN-side interface must be called wg0 for router-control.json5's rules
        iface=$(ip -o -4 addr show | awk -v a="$RENAME_TO_WG0/" 'index($4, a) == 1 {print $2}')
        ip link set "$iface" down && ip link set "$iface" name wg0 && ip link set wg0 up
    fi
    exec sleep infinity
    ;;
router)
    exec ros2 run rmw_zenoh_cpp rmw_zenohd
    ;;
node)
    shift
    export KYON_RMW=zenoh
    register-python-argcomplete() { :; }   # not installed in the sim image
    source /kyon_config/docker/${PROFILE}_profile_docker.bash
    exec "$@"
    ;;
*)
    exec "$@"
    ;;
esac
