"""Launch for a PC: the robot launch plus the example listener."""

from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument, IncludeLaunchDescription
from launch.substitutions import LaunchConfiguration, PathJoinSubstitution
from launch_ros.actions import Node
from launch_ros.substitutions import FindPackageShare


def generate_launch_description() -> LaunchDescription:
    robot_launch = PathJoinSubstitution(
        [FindPackageShare("demo_bringup"), "launch", "robot.launch.py"]
    )
    return LaunchDescription(
        [
            DeclareLaunchArgument(
                "rate", default_value="1.0", description="Messages per second"
            ),
            IncludeLaunchDescription(
                robot_launch,
                launch_arguments={"rate": LaunchConfiguration("rate")}.items(),
            ),
            Node(package="demo_listener", executable="listener", output="screen"),
        ]
    )
