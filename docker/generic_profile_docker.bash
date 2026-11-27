SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"

# ros2 middleware config: cyclone or zenoh, chosen in network/rmw.bash
source $SCRIPT_DIR/../network/rmw.bash
if [ "$KYON_RMW" = "zenoh" ]; then
    export RMW_IMPLEMENTATION=rmw_zenoh_cpp
    export ZENOH_SESSION_CONFIG_URI=$SCRIPT_DIR/../network/zenoh/session-local.json5
    unset CYCLONEDDS_URI ROS_AUTOMATIC_DISCOVERY_RANGE
else
    export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
fi

# cl config
export CONCERT_LAUNCHER_DEFAULT_CONFIG=$SCRIPT_DIR/../gui/launcher_config.yaml

# argcomplete
eval "$(register-python-argcomplete forest)"
eval "$(register-python-argcomplete concert_launcher)"
eval "$(register-python-argcomplete ecat)"

