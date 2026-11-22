# zsh-only helpers for tools/shell/init.sh.
# shellcheck shell=zsh

# Source a ROS setup.zsh or local_setup.zsh, if it exists.
#
# The argcomplete hooks it runs do `source ${0:a:h}/<name>-argcomplete.bash`.
# $0 is not the hook there, so the path is wrong and the source fails. While
# the setup file is read, those three names are sent to the real files.
_ws_zsh_source() {
  local _target="$1"
  [ -f "$_target" ] || return 0

  source() {
    local _real=""
    case "${1##*/}" in
      ros2-argcomplete.bash)
        _real="/opt/ros/${ROS_DISTRO}/share/ros2cli/environment/ros2-argcomplete.bash"
        ;;
      rosidl-argcomplete.bash)
        _real="/opt/ros/${ROS_DISTRO}/share/rosidl_cli/environment/rosidl-argcomplete.bash"
        ;;
      ament_index-argcomplete.bash)
        _real="/opt/ros/${ROS_DISTRO}/share/ament_index_python/environment/ament_index-argcomplete.bash"
        ;;
    esac
    if [ -n "$_real" ] && [ -f "$_real" ]; then
      builtin source "$_real"
      return
    fi
    builtin source "$@"
  }

  builtin source "$_target"
  unset -f source
}

# Tab completion for ros2, rosidl and ament_index. The hooks are bash scripts,
# which zsh can use once bashcompinit is loaded.
if [[ -o interactive ]]; then
  autoload -Uz +X compinit bashcompinit 2>/dev/null
  (( $+functions[compdef] )) || compinit -u 2>/dev/null
  bashcompinit 2>/dev/null
  for _ws_hook in \
    "/opt/ros/${ROS_DISTRO}/share/ros2cli/environment/ros2-argcomplete.bash" \
    "/opt/ros/${ROS_DISTRO}/share/rosidl_cli/environment/rosidl-argcomplete.bash" \
    "/opt/ros/${ROS_DISTRO}/share/ament_index_python/environment/ament_index-argcomplete.bash"
  do
    [[ -f $_ws_hook ]] && builtin source "$_ws_hook"
  done
  unset _ws_hook
fi
