SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"

# ros2 middleware config
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp

# override concert launcher config using new remote config api
export CONCERT_LAUNCHER_DEFAULT_CONFIG='sftp://kyon@10.24.15.102/home/kyon/kyon_config/gui/launcher_config.yaml'

# argcomplete
eval "$(register-python-argcomplete forest)"
eval "$(register-python-argcomplete concert_launcher)"
eval "$(register-python-argcomplete ecat)"

