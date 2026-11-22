#!/usr/bin/env bash
# Build the selected packages of deps.repos into /opt/ws-deps/install, which
# the container sources below the workspace. Run as root while the image is
# built (see Dockerfile).
#
# /opt/ws-image/deps-selection lists the packages, one "name:deps/<path>" per
# line. It is written by the manifests stage of the Dockerfile.
#
# Environment:
#   ROS_DISTRO         ROS distribution to resolve rosdep keys for
#   ROSDEP_SKIP_KEYS   rosdep keys to ignore, separated by spaces
set -euo pipefail

selection=/opt/ws-image/deps-selection
if [ ! -s "${selection}" ]; then
    echo "No packages from deps.repos are needed."
    exit 0
fi

names=()
paths=()
echo "Building from deps.repos:"
while IFS=: read -r name path; do
    echo "  - ${name}"
    names+=("${name}")
    paths+=("/opt/ws-deps/src/${path#deps/}")
done <"${selection}"

# The ROS setup files read unset variables.
set +u
# shellcheck source=/dev/null
source "/opt/ros/${ROS_DISTRO}/setup.bash"
set -u

apt-get update
rosdep update --rosdistro "${ROS_DISTRO}"
skip_keys=()
if [ -n "${ROSDEP_SKIP_KEYS:-}" ]; then
    skip_keys=(--skip-keys "${ROSDEP_SKIP_KEYS}")
fi
# Their tests are not built, so their test dependencies are left out.
rosdep install --rosdistro "${ROS_DISTRO}" --default-yes --ignore-src \
    --dependency-types build --dependency-types buildtool \
    --dependency-types build_export --dependency-types buildtool_export \
    --dependency-types exec \
    --from-paths "${paths[@]}" "${skip_keys[@]}"

cd /opt/ws-deps
colcon build --base-paths src --merge-install --packages-select "${names[@]}" \
    --cmake-args -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF
rm -rf build log /var/lib/apt/lists/*
