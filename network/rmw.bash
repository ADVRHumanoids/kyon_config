# ROS 2 middleware for the whole robot: "cyclone" (default) or "zenoh".
# rmw_zenoh and CycloneDDS do not talk to each other: every robot PC and every
# remote client must use the same value. See network/zenoh/README.md.
export KYON_RMW=${KYON_RMW:-cyclone}
