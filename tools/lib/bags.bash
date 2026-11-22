# Rosbag recording state, shared by ws-bags and ws-launch.
# Source after common.bash.
# shellcheck shell=bash

# How many bag directories to keep; the oldest are deleted.
: "${WS_BAG_KEEP:=4}"
: "${WS_BAG_DIR:=${WS_CACHE}/bags}"
: "${WS_BAG_STORAGE:=mcap}"
# Extra arguments for `ros2 bag record`.
: "${WS_BAG_ARGS:=}"
# 1 = also record Image, CompressedImage and PointCloud2 topics.
: "${WS_BAG_ALL:=0}"

# `bags on` and `bags off` write this file, so the choice outlives the shell.
ws_bag_flag_file() {
    printf '%s' "${WS_CACHE}/bag_record"
}

# WS_BAG_RECORD=1|0 in the environment wins over the flag file.
ws_bag_enabled() {
    case "${WS_BAG_RECORD:-}" in
        1 | on | true | yes) return 0 ;;
        0 | off | false | no) return 1 ;;
    esac
    local flag
    flag="$(ws_bag_flag_file)"
    if [ -f "${flag}" ]; then
        case "$(tr -d '[:space:]' <"${flag}")" in
            1 | on | true | yes) return 0 ;;
        esac
    fi
    return 1
}

# Print the stored bag directories, newest first.
ws_bag_dirs() {
    local dir
    [ -d "${WS_BAG_DIR}" ] || return 0
    for dir in "${WS_BAG_DIR}"/*/; do
        [ -d "${dir}" ] || continue
        printf '%s\n' "${dir%/}"
    done | sort -r
}

# Delete all but the newest <keep> bag directories.
ws_prune_bags() {
    local keep="${1:-${WS_BAG_KEEP}}"
    local dirs=()
    local dir
    while IFS= read -r dir; do
        [ -n "${dir}" ] && dirs+=("${dir}")
    done < <(ws_bag_dirs)
    local i
    for ((i = keep; i < ${#dirs[@]}; i++)); do
        echo "Removing old bag: $(basename "${dirs[i]}")"
        rm -rf "${dirs[i]}"
    done
}
