"""Fake QT128: publish a PointCloud2 of LIDAR_POINTS x 32 B at LIDAR_RATE Hz."""
import os

import rclpy
from rclpy.node import Node
from sensor_msgs.msg import PointCloud2, PointField

POINT_STEP = 32


def main():
    rclpy.init()
    node = Node("fake_lidar")
    n = int(os.environ.get("LIDAR_POINTS", "100000"))
    rate = float(os.environ.get("LIDAR_RATE", "10"))
    pub = node.create_publisher(PointCloud2, "/lidar_points", 10)

    msg = PointCloud2()
    msg.header.frame_id = "hesai_lidar"
    msg.height, msg.width = 1, n
    msg.fields = [PointField(name=c, offset=4 * i, datatype=PointField.FLOAT32, count=1)
                  for i, c in enumerate("xyz")]
    msg.point_step, msg.row_step = POINT_STEP, POINT_STEP * n
    msg.data = bytes(POINT_STEP * n)

    def tick():
        msg.header.stamp = node.get_clock().now().to_msg()
        pub.publish(msg)

    node.create_timer(1.0 / rate, tick)
    node.get_logger().info(f"{n} points ({POINT_STEP * n / 1e6:.1f} MB) at {rate} Hz")
    rclpy.spin(node)


if __name__ == "__main__":
    main()
