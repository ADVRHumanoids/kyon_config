FROM ros:jazzy-ros-core
RUN apt-get update && apt-get install -y --no-install-recommends \
        ros-jazzy-rmw-zenoh-cpp iproute2 && \
    rm -rf /var/lib/apt/lists/*
COPY --chmod=0755 sim-entrypoint.bash /sim-entrypoint.bash
ENTRYPOINT ["/sim-entrypoint.bash"]
