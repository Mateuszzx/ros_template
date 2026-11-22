"""Example node that publishes a counter on /chatter."""

import rclpy
from rclpy.executors import ExternalShutdownException
from rclpy.node import Node
from std_msgs.msg import String


def format_message(count: int) -> str:
    """Return the text published for the given count."""
    return f"Hello from the workspace: {count}"


class Talker(Node):
    """Publishes one message per timer tick. The `rate` parameter is in Hz."""

    def __init__(self) -> None:
        super().__init__("talker")
        rate = self.declare_parameter("rate", 1.0).value
        self._count = 0
        self._publisher = self.create_publisher(String, "chatter", 10)
        self.create_timer(1.0 / rate, self._publish)

    def _publish(self) -> None:
        message = String(data=format_message(self._count))
        self._publisher.publish(message)
        self.get_logger().info(message.data)
        self._count += 1


def main() -> None:
    rclpy.init()
    try:
        rclpy.spin(Talker())
    except (KeyboardInterrupt, ExternalShutdownException):
        pass
    finally:
        rclpy.try_shutdown()


if __name__ == "__main__":
    main()
