#!/usr/bin/env bash
# Container entrypoint: source ROS, the source dependencies and the workspace
# if it has been built, then run the command.
set -e

# With network_mode: host and a custom hostname, /etc/hosts has no entry for
# that name and sudo prints "unable to resolve host". Add one.
if command -v hostname >/dev/null 2>&1; then
    name="$(hostname)"
    if [ -n "${name}" ] && ! grep -qE "(^|[[:space:]])${name}([[:space:]]|$)" /etc/hosts 2>/dev/null; then
        echo "127.0.0.1 ${name}" | sudo tee -a /etc/hosts >/dev/null 2>&1 || true
    fi
fi

# ROS, then the packages built from deps.repos, then the workspace.
# shellcheck source=/dev/null
source "/opt/ros/${ROS_DISTRO}/setup.bash"
for prefix in /opt/ws-deps/install "${WS_ROOT}/install"; do
    if [ -f "${prefix}/local_setup.bash" ]; then
        # shellcheck source=/dev/null
        source "${prefix}/local_setup.bash"
    fi
done

exec "$@"
