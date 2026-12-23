SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"

# ros config
export ROS_IP=10.24.15.101
export ROS_MASTER_URI=http://10.24.15.100:11311

# enable ros2 alias to login into docker container
source $SCRIPT_DIR/../docker/kyon-noble-ros2-jetpack-r36.5/setup.sh

# configure zenoh bridge to listen on all interfaces (default)
export ZENOH_BRIDGE_ARGS=""

# ssh aliases
alias ssh_embedded='ssh embedded@amax-kyon-iit'
alias ssh_control='ssh kyon@kyon-control'

# config path
export CONFIG_PATH_DOCKER=docker/perception_profile_docker.bash

# set concert launcher output folder
export CONCERT_LAUNCHER_STDOUT_PATH=/var/log/concert_launcher

# override concert launcher config using new remote config api
export CONCERT_LAUNCHER_DEFAULT_CONFIG='sftp://kyon@10.24.15.102/home/kyon/kyon_config/gui/launcher_config.yaml'