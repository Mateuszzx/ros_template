# Loads the workspace configuration on the host. Source this, then call
# ws_load_config.
#
# Files are read in this order, later ones winning:
#   project.env            project-wide settings
#   devices/<device>.env   the device selected by `just setup` (stored in .device)
#   .env                   optional local overrides, not committed
#
# Set WS_DEVICE in the environment to use another device for one command.
# shellcheck shell=bash

WS_HOST_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

ws_log() {
    echo "[${PROJECT:-ws}] $*" >&2
}

ws_die() {
    echo "error: $*" >&2
    exit 1
}

# Print the device names that have a file in devices/.
ws_list_devices() {
    local file
    for file in "${WS_HOST_ROOT}"/devices/*.env; do
        [ -f "${file}" ] || continue
        basename "${file}" .env
    done
}

ws_load_config() {
    local device="${WS_DEVICE:-}"

    if [ -z "${device}" ] && [ -f "${WS_HOST_ROOT}/.device" ]; then
        device="$(tr -d '[:space:]' <"${WS_HOST_ROOT}/.device")"
    fi
    [ -n "${device}" ] || ws_die "no device selected. Run: just setup"
    [ -f "${WS_HOST_ROOT}/devices/${device}.env" ] ||
        ws_die "unknown device '${device}'. Available: $(ws_list_devices | tr '\n' ' ')"

    set -a
    # shellcheck source=/dev/null
    source "${WS_HOST_ROOT}/project.env"
    # shellcheck source=/dev/null
    source "${WS_HOST_ROOT}/devices/${device}.env"
    if [ -f "${WS_HOST_ROOT}/.env" ]; then
        # shellcheck source=/dev/null
        source "${WS_HOST_ROOT}/.env"
    fi
    set +a

    [ -n "${PROJECT:-}" ] || ws_die "PROJECT is not set in project.env"
    [ -n "${ROS_DISTRO:-}" ] || ws_die "ROS_DISTRO is not set in project.env"
    [ -n "${BASE_IMAGE:-}" ] || ws_die "BASE_IMAGE is not set in devices/${device}.env"

    export WS_DEVICE="${device}"
    export WS_SHELL="${WS_SHELL:-bash}"
    export ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-0}"
    export RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION:-rmw_cyclonedds_cpp}"
    # The container user gets the host user's ids so bind-mounted files keep
    # their owner. Override with WS_UID/WS_GID when publishing a shared image
    # (CI uses 1000 so a typical Pi user matches).
    WS_UID="${WS_UID:-$(id -u)}"
    WS_GID="${WS_GID:-$(id -g)}"
    export WS_UID WS_GID
    export COMPOSE_PROJECT_NAME="${PROJECT}"

    # Registry for `just push` / `just pull`. IMAGE_REGISTRY in project.env or
    # .env wins; otherwise ghcr.io/<github-owner> from the origin remote.
    if [ -z "${IMAGE_REGISTRY:-}" ]; then
        IMAGE_REGISTRY="$(ws_default_image_registry || true)"
    fi
    export IMAGE_REGISTRY="${IMAGE_REGISTRY:-}"
}

# ghcr.io/<owner> from origin, or empty when the remote is not GitHub.
ws_default_image_registry() {
    local url owner
    url="$(git -C "${WS_HOST_ROOT}" remote get-url origin 2>/dev/null || true)"
    [ -n "${url}" ] || return 1
    owner="$(printf '%s\n' "${url}" | sed -nE 's#.*(github\.com[:/])([^/]+)/.*#\2#p')"
    [ -n "${owner}" ] || return 1
    # GHCR repository names must be lowercase.
    printf 'ghcr.io/%s\n' "$(printf '%s' "${owner}" | tr '[:upper:]' '[:lower:]')"
}

# Full remote image name: <registry>/<project>-ws:<device>
ws_remote_image() {
    [ -n "${IMAGE_REGISTRY:-}" ] ||
        ws_die "IMAGE_REGISTRY is not set. Add it to project.env (e.g. ghcr.io/myuser) or set a GitHub origin remote."
    printf '%s/%s-ws:%s\n' "${IMAGE_REGISTRY}" "${PROJECT}" "${WS_DEVICE}"
}
