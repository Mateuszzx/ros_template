# Shared by the tools/bin/ws-* scripts, which run inside the container.
# shellcheck shell=bash

WS_ROOT="${WS_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
export WS_ROOT
# Lives in the bind-mounted workspace, so it survives recreating the container.
export WS_CACHE="${WS_CACHE:-${WS_ROOT}/.cache/ws}"

ws_die() {
    echo "error: $*" >&2
    exit 1
}

# The ROS setup files read unset variables, so nounset is off while they run.
_ws_source() {
    set +u
    # shellcheck source=/dev/null
    source "$1"
    set -u
}

# Source what the workspace builds on, unless the calling shell already has
# it: the ROS installation and the packages the image built from deps.repos.
ws_ensure_underlay() {
    if [ -z "${AMENT_PREFIX_PATH:-}" ]; then
        [ -n "${ROS_DISTRO:-}" ] || ws_die "ROS_DISTRO is not set"
        _ws_source "/opt/ros/${ROS_DISTRO}/setup.bash"
        if [ -f /opt/ws-deps/install/local_setup.bash ]; then
            _ws_source /opt/ws-deps/install/local_setup.bash
        fi
    fi
}

# Source ROS and the built workspace. The workspace is sourced every time,
# because the calling shell may predate a build made from another shell.
ws_ensure_ros() {
    ws_ensure_underlay
    if [ -f "${WS_ROOT}/install/local_setup.bash" ]; then
        _ws_source "${WS_ROOT}/install/local_setup.bash"
    fi
}

# Print "name:path" for the packages matching the given queries.
# Arguments are passed to tools/colcon/select_packages.py.
ws_select_packages() {
    (cd "${WS_ROOT}" && python3 "${WS_ROOT}/tools/colcon/select_packages.py" "$@")
}
