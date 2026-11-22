#!/usr/bin/env bash
# Install ROS from the ROS apt repository. Run as root while the image is
# built, when the base image has no /opt/ros/$ROS_DISTRO (see Dockerfile).
#
# The base image must be the Ubuntu release that ROS_DISTRO has packages for:
# 22.04 for humble, 24.04 for jazzy and kilted, 26.04 for lyrical.
set -euo pipefail

: "${ROS_DISTRO:?ROS_DISTRO is not set}"

apt-get update
apt-get install -y --no-install-recommends ca-certificates curl

# shellcheck source=/dev/null
codename="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-${VERSION_CODENAME}}")"
keyring=/usr/share/keyrings/ros-archive-keyring.gpg
curl -fsSL https://raw.githubusercontent.com/ros/rosdistro/master/ros.key -o "${keyring}"
echo "deb [arch=$(dpkg --print-architecture) signed-by=${keyring}] http://packages.ros.org/ros2/ubuntu ${codename} main" \
    >/etc/apt/sources.list.d/ros2.list

apt-get update
if ! apt-cache show "ros-${ROS_DISTRO}-ros-base" >/dev/null 2>&1; then
    echo "error: ROS ${ROS_DISTRO} has no packages for Ubuntu ${codename}." >&2
    echo "Use a BASE_IMAGE with the Ubuntu release of that ROS distribution." >&2
    exit 1
fi
apt-get install -y --no-install-recommends "ros-${ROS_DISTRO}-ros-base"
rm -rf /var/lib/apt/lists/*
