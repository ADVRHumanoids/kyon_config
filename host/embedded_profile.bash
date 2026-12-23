SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"

# kernel version
export KERNEL_VER=$(uname -r | cut -d '.' -f 1)

# ros config
export ROS_IP=10.24.15.100
export ROS_MASTER_URI=http://$ROS_IP:11311

# enable ros2 alias to login into docker container
source $SCRIPT_DIR/../docker/kyon-noble-ros2-xeno/setup.sh

# config path
export CONFIG_PATH_DOCKER=docker/embedded_profile_docker.bash

# set concert launcher output folder
export CONCERT_LAUNCHER_STDOUT_PATH=/var/log/concert_launcher

# override concert launcher config using new remote config api
export CONCERT_LAUNCHER_DEFAULT_CONFIG='sftp://kyon@10.24.15.102/home/kyon/kyon_config/gui/launcher_config.yaml'