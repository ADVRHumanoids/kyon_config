FROM hhcmhub/xbot2-noble-robot:v1.0.18

# kyon specific packages
RUN cd xbot2_ws && \ 
    sudo chown user src && \ 
    cd recipes/multidof_recipes && git pull origin ros2 && \
    forest grow iit-kyon-ros-pkg xbot2_diagnostics

# source mounted kyon_config
RUN echo 'source ~/xbot2_ws/src/kyon_config/$CONFIG_PATH_DOCKER' >> ~/.bashrc

# realsense and Intel VAAPI runtime (needed by rtsp_image_transport's H.264 VAAPI encoder)
RUN sudo apt update && sudo apt install -y \
    ros-$ROS_DISTRO-realsense2-camera \
    ros-$ROS_DISTRO-rtsp-image-transport \
    ros-$ROS_DISTRO-rmw-zenoh-cpp \
    intel-media-va-driver-non-free \
    vainfo
