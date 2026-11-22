"""Launch for the robot's computer: starts the example talker."""

from launch import LaunchDescription
from launch.actions import DeclareLaunchArgument
from launch.substitutions import LaunchConfiguration
from launch_ros.actions import Node
from launch_ros.parameter_descriptions import ParameterValue


def generate_launch_description() -> LaunchDescription:
    return LaunchDescription(
        [
            DeclareLaunchArgument(
                "rate", default_value="1.0", description="Messages per second"
            ),
            Node(
                package="demo_talker",
                executable="talker",
                output="screen",
                parameters=[
                    {
                        "rate": ParameterValue(
                            LaunchConfiguration("rate"), value_type=float
                        )
                    }
                ],
            ),
        ]
    )
