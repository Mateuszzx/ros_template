# Interactive shell setup for the workspace container.
# Sourced from ~/.bashrc and ~/.zshrc (see docker/Dockerfile).
#
# Written in the syntax bash and zsh share. The work is done by the scripts in
# tools/bin; the functions here exist only for what a script cannot do, which
# is change the shell that called it (re-source the workspace after a build,
# export a variable, stand in for `ros2`).
# shellcheck shell=bash

if [ -z "${WS_ROOT:-}" ] || [ ! -d "${WS_ROOT}/tools" ]; then
    echo "tools/shell/init.sh: WS_ROOT is not set to the workspace" >&2
    return 1
fi

export WS_CACHE="${WS_CACHE:-${WS_ROOT}/.cache/ws}"
export RCUTILS_COLORIZED_OUTPUT="${RCUTILS_COLORIZED_OUTPUT:-1}"
export ROS2CLI_COLOR_OUTPUT="${ROS2CLI_COLOR_OUTPUT:-1}"

case ":${PATH}:" in
    *":${WS_ROOT}/tools/bin:"*) ;;
    *) export PATH="${WS_ROOT}/tools/bin:${PATH}" ;;
esac

if [ -n "${ZSH_VERSION:-}" ]; then
    # shellcheck source=/dev/null
    . "${WS_ROOT}/tools/shell/ros.zsh"
fi

# Source the ROS installation, then the packages the image built from
# deps.repos, then the workspace. The last two only if they exist.
_ws_source_ros() {
    local _ws_prefix
    for _ws_prefix in "/opt/ros/${ROS_DISTRO}" /opt/ws-deps/install "${WS_ROOT}/install"; do
        if [ -n "${ZSH_VERSION:-}" ]; then
            _ws_zsh_source "${_ws_prefix}/local_setup.zsh"
        elif [ -f "${_ws_prefix}/local_setup.bash" ]; then
            # shellcheck source=/dev/null
            . "${_ws_prefix}/local_setup.bash"
        fi
    done
}
_ws_source_ros

# ── Workspace commands ───────────────────────────────────────

# build [query ...]: build packages, then pick up the result in this shell.
build() {
    ws-build "$@" || return
    _ws_source_ros
}

# clean [query ...]: remove build artifacts and drop them from this shell.
clean() {
    ws-clean "$@" || return
    unset AMENT_PREFIX_PATH CMAKE_PREFIX_PATH
    _ws_source_ros
}

# format: format the Python and C/C++ sources in src/.
format() {
    ws-format "$@"
}

# lint [query ...]: check the code with ruff, ty and clang-tidy.
lint() {
    ws-lint "$@"
}

# tests [query ...]: run the colcon tests. Not called `test`, which is a shell
# builtin.
tests() {
    ws-test "$@"
}

# bags [on|off]: switch rosbag recording of launches, or list the stored bags.
bags() {
    ws-bags "$@" || return
    case "${1:-}" in
        on | 1 | enable) export WS_BAG_RECORD=1 ;;
        off | 0 | disable) export WS_BAG_RECORD=0 ;;
    esac
}

# `ros2 launch` goes through ws-launch, which records a rosbag while recording
# is on. Every other ros2 command is untouched.
ros2() {
    if [ "${1:-}" = "launch" ]; then
        shift
        ws-launch "$@"
    else
        command ros2 "$@"
    fi
}

# ── Shell polish ─────────────────────────────────────────────

export CLICOLOR=1
if [ -z "${LS_COLORS:-}" ] && command -v dircolors >/dev/null 2>&1; then
    eval "$(dircolors -b 2>/dev/null)" || true
fi
alias ls='ls --color=auto'
alias grep='grep --color=auto'
alias ll='ls -alF --color=auto'
alias la='ls -A --color=auto'

# zsh takes its prompt from docker/zsh/prompt.zsh.
if [ -z "${ZSH_VERSION:-}" ]; then
    case $- in
        *i*) PS1='\[\e[1;36m\]\u@\h\[\e[0m\]:\[\e[1;34m\]\w\[\e[0m\]\$ ' ;;
    esac
fi
