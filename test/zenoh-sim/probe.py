"""probe.py TOPIC TYPE SECONDS: subscribe and print the received rate."""
import sys
import time

import rclpy
from rclpy.node import Node
from rosidl_runtime_py.utilities import get_message


def main():
    topic, type_name, seconds = sys.argv[1], sys.argv[2], float(sys.argv[3])
    rclpy.init()
    node = Node("probe")
    stamps = []
    node.create_subscription(get_message(type_name), topic,
                             lambda _: stamps.append(time.monotonic()), 10)
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        rclpy.spin_once(node, timeout_sec=0.1)
    if len(stamps) < 2:
        print(f"{topic}: rate=0.0 msgs={len(stamps)}")
    else:
        print(f"{topic}: rate={(len(stamps) - 1) / (stamps[-1] - stamps[0]):.1f} msgs={len(stamps)}")
    node.destroy_node()
    rclpy.shutdown()


if __name__ == "__main__":
    main()
