SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"

# ros2 middleware config: cyclone or zenoh, chosen in network/rmw.bash
source $SCRIPT_DIR/../network/rmw.bash
if [ "$KYON_RMW" = "zenoh" ]; then
    # nodes join the local zenoh_router_client, which links to the robot's router;
    # same domain as the robot, since rmw_zenoh puts the domain id in its key expressions
    export RMW_IMPLEMENTATION=rmw_zenoh_cpp
    export ZENOH_SESSION_CONFIG_URI=$SCRIPT_DIR/../network/zenoh/session-local.json5
    export ROS_DOMAIN_ID=0
    unset CYCLONEDDS_URI ROS_AUTOMATIC_DISCOVERY_RANGE
else
    export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp

    # specific ros domain id for clients to avoid any overlap with the local ros2 network
    export ROS_DOMAIN_ID=42

    # configure ros automatic discovery range to localhost only, to avoid any overlap with the robot's lan
    export ROS_AUTOMATIC_DISCOVERY_RANGE=LOCALHOST
fi
