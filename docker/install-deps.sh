#!/usr/bin/env bash
# Install everything the selected workspace packages declare. Run as root while
# the image is built (see Dockerfile).
#
#   package.xml        resolved with rosdep
#   apt_packages.txt   apt packages, one per line, # for comments
#   requirements.txt   pip requirements
#
# /opt/ws-image/manifests holds src/ reduced to those files, and `selection`,
# which lists the selected packages, one "name:<path>" per line. Both are
# written by the manifests stage of the Dockerfile.
#
# Environment:
#   ROS_DISTRO         ROS distribution to resolve rosdep keys for
#   ROSDEP_SKIP_KEYS   rosdep keys to ignore, separated by spaces
set -euo pipefail

cd /opt/ws-image/manifests

paths=()
while IFS=: read -r name path; do
    case "${path}" in
        src/*)
            [ ${#paths[@]} -gt 0 ] || echo "Installing dependencies of:"
            echo "  - ${name}"
            paths+=("${path}")
            ;;
    esac
done <selection
if [ ${#paths[@]} -eq 0 ]; then
    echo "No packages in src/, nothing to install."
    exit 0
fi

# rosdep leaves out the packages it finds in the sourced environment. Sourcing
# the packages built from deps.repos keeps it from looking for them in apt.
set +u
# shellcheck source=/dev/null
source "/opt/ros/${ROS_DISTRO}/setup.bash"
if [ -f /opt/ws-deps/install/local_setup.bash ]; then
    # shellcheck source=/dev/null
    source /opt/ws-deps/install/local_setup.bash
fi
set -u

apt-get update

rosdep update --rosdistro "${ROS_DISTRO}"
skip_keys=()
if [ -n "${ROSDEP_SKIP_KEYS:-}" ]; then
    skip_keys=(--skip-keys "${ROSDEP_SKIP_KEYS}")
fi
rosdep install --rosdistro "${ROS_DISTRO}" --default-yes --ignore-src \
    --from-paths "${paths[@]}" "${skip_keys[@]}"

apt_packages=()
for path in "${paths[@]}"; do
    [ -f "${path}/apt_packages.txt" ] || continue
    while IFS= read -r line || [ -n "${line}" ]; do
        line="${line%%#*}"
        read -r -a words <<<"${line}"
        apt_packages+=("${words[@]}")
    done <"${path}/apt_packages.txt"
done
if [ ${#apt_packages[@]} -gt 0 ]; then
    echo "Installing apt packages: ${apt_packages[*]}"
    apt-get install -y --no-install-recommends "${apt_packages[@]}"
fi

for path in "${paths[@]}"; do
    [ -f "${path}/requirements.txt" ] || continue
    echo "Installing pip requirements of ${path}"
    python3 -m pip install --no-cache-dir -r "${path}/requirements.txt"
done

rm -rf /var/lib/apt/lists/*
