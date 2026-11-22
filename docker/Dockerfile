# syntax=docker/dockerfile:1
#
# Workspace image, the same definition for every device. Build it with
# `just image`, which passes the arguments below from project.env and
# devices/<device>.env.
#
# The image holds ROS, the development tools, the source dependencies listed in
# deps.repos (built) and every dependency of the workspace packages. The
# workspace itself is bind-mounted at WS_ROOT and built there with `build`.
#
# Do not name build arguments UID or GID: they leak into $UID and break scripts
# that check the real user id.

ARG BASE_IMAGE

# ── base: ROS and the development tools ──────────────────────
FROM ${BASE_IMAGE} AS base

# Official ROS images may set a non-root USER; the build steps need root.
USER root
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ARG ROS_DISTRO
ARG RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
ARG DEBIAN_FRONTEND=noninteractive

ENV LANG=en_US.UTF-8 \
    ROS_DISTRO=${ROS_DISTRO} \
    RMW_IMPLEMENTATION=${RMW_IMPLEMENTATION} \
    PIP_BREAK_SYSTEM_PACKAGES=1 \
    QT_X11_NO_MITSHM=1

# ROS itself, when the base image does not bring it (a CUDA image, for example).
COPY docker/install-ros.sh /opt/ws-image/install-ros.sh
RUN [ -d "/opt/ros/${ROS_DISTRO}" ] || /opt/ws-image/install-ros.sh

# Development tools and the ROS middleware.
RUN apt-get update && apt-get install -y --no-install-recommends \
        locales ca-certificates sudo \
        build-essential cmake git curl wget \
        nano vim bc \
        zsh fzf btop \
        usbutils net-tools iproute2 iputils-ping \
        python3-pip python3-venv python3-setuptools \
        python3-colcon-common-extensions python3-colcon-mixin \
        python3-rosdep python3-vcstool \
        clang-format clang-tidy \
        "ros-${ROS_DISTRO}-${RMW_IMPLEMENTATION//_/-}" \
    && locale-gen en_US.UTF-8 \
    && (rosdep init 2>/dev/null || true) \
    && rm -rf /var/lib/apt/lists/*

# ruff, ty and pre-commit, at the versions pinned in docker/python-tools.txt.
# They get their own virtual environment, because their dependencies clash
# with the apt-installed Python packages that ROS and colcon use. Only the
# commands are linked onto PATH, not the environment's python and pip.
COPY docker/python-tools.txt /opt/ws-image/python-tools.txt
RUN python3 -m venv /opt/ws-image/python-tools \
    && /opt/ws-image/python-tools/bin/pip install --no-cache-dir \
        -r /opt/ws-image/python-tools.txt \
    && find /opt/ws-image/python-tools/bin -type f -executable \
        ! -name 'python*' ! -name 'pip*' ! -name 'activate*' \
        -exec ln -s -t /usr/local/bin {} +

# ── deps-src: the repositories of deps.repos ─────────────────
# Imported with vcstool at the versions the file pins. The .git directories
# are dropped, so the result is the same on every build of the same file.
FROM base AS deps-src
COPY deps.repos /tmp/deps.repos
RUN mkdir -p /opt/ws-deps/src \
    && if python3 -c 'import sys, yaml; sys.exit(not (yaml.safe_load(open("/tmp/deps.repos")) or {}).get("repositories"))'; then \
        vcs import --input /tmp/deps.repos --shallow --retry 3 /opt/ws-deps/src \
        && find /opt/ws-deps/src -name .git -prune -exec rm -rf {} +; \
    fi

# ── manifests: what to install and build ─────────────────────
# src/ and the deps.repos sources, reduced to the files that declare
# dependencies, and the packages selected for this device. Editing source code
# leaves the result unchanged, so the layers of the dev stage that copy from
# here are reused until a package.xml, apt_packages.txt or requirements.txt
# changes.
FROM base AS manifests
ARG PACKAGES=""
COPY tools/colcon/select_packages.py /tmp/select_packages.py
COPY src /manifests/src
COPY --from=deps-src /opt/ws-deps/src /manifests/deps
WORKDIR /manifests
RUN find . \( -type f -o -type l \) \
        ! -name package.xml ! -name apt_packages.txt ! -name requirements.txt \
        ! -name COLCON_IGNORE ! -name AMENT_IGNORE ! -name CATKIN_IGNORE \
        -delete \
    && find . -mindepth 1 -depth -type d -empty -delete \
    && mkdir -p src deps \
    && read -r -a queries <<<"${PACKAGES}" \
    && python3 /tmp/select_packages.py --strict --src src --src deps "${queries[@]}" \
        > selection \
    && (grep ':deps/' selection > deps-selection || true)

# ── dev ──────────────────────────────────────────────────────
FROM base AS dev

ARG ROSDEP_SKIP_KEYS=""

# 1. The packages of deps.repos that the device's packages need, built into
#    /opt/ws-deps/install. Rebuilt only when deps.repos or that selection
#    changes.
COPY docker/build-deps.sh /opt/ws-image/build-deps.sh
COPY --from=deps-src /opt/ws-deps/src /opt/ws-deps/src
COPY --from=manifests /manifests/deps-selection /opt/ws-image/deps-selection
RUN /opt/ws-image/build-deps.sh

# 2. Dependencies of the workspace packages.
COPY docker/install-deps.sh /opt/ws-image/install-deps.sh
COPY --from=manifests /manifests/src /opt/ws-image/manifests/src
COPY --from=manifests /manifests/selection /opt/ws-image/manifests/selection
RUN /opt/ws-image/install-deps.sh

# 3. A user with the host user's ids, so bind-mounted files keep their owner.
#    An existing user or group with those ids is renamed.
ARG WS_USER=ros
ARG WS_UID=1000
ARG WS_GID=1000
ARG WS_SHELL=zsh
RUN if getent group "${WS_GID}" >/dev/null; then \
        groupmod -n "${WS_USER}" "$(getent group "${WS_GID}" | cut -d: -f1)"; \
    else \
        groupadd -g "${WS_GID}" "${WS_USER}"; \
    fi \
    && if getent passwd "${WS_UID}" >/dev/null; then \
        usermod -l "${WS_USER}" -m -d "/home/${WS_USER}" -s "$(command -v "${WS_SHELL}")" \
            "$(getent passwd "${WS_UID}" | cut -d: -f1)"; \
    else \
        useradd -m -u "${WS_UID}" -g "${WS_GID}" -s "$(command -v "${WS_SHELL}")" "${WS_USER}"; \
    fi \
    && usermod -aG dialout,video,sudo,plugdev "${WS_USER}" \
    && (getent group input >/dev/null && usermod -aG input "${WS_USER}" || true) \
    && echo "${WS_USER} ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/${WS_USER}" \
    && mkdir -p "/home/${WS_USER}/ros2_ws" "/home/${WS_USER}/.ros" \
    && if [ -d /root/.ros/rosdep ]; then cp -a /root/.ros/rosdep "/home/${WS_USER}/.ros/"; fi \
    && chown -R "${WS_UID}:${WS_GID}" "/home/${WS_USER}/ros2_ws" "/home/${WS_USER}/.ros"

COPY docker/zsh/ /opt/ws-image/zsh/
COPY docker/entrypoint.sh /usr/local/bin/ws-entrypoint

# WS_ROOT must match the bind-mount target in compose.yaml.
ENV WS_ROOT=/home/${WS_USER}/ros2_ws \
    WS_SHELL=${WS_SHELL}
ENV PATH=${WS_ROOT}/tools/bin:${PATH} \
    CYCLONEDDS_URI=file://${WS_ROOT}/config/cyclone-dds.xml

USER ${WS_USER}
WORKDIR ${WS_ROOT}

# 4. Interactive shells load the workspace commands from the bind-mounted
#    tools/shell/init.sh. zsh also gets Oh My Zsh, autosuggestions and fzf.
RUN hook='[ -f "${WS_ROOT}/tools/shell/init.sh" ] && . "${WS_ROOT}/tools/shell/init.sh"' \
    && echo "${hook}" >> ~/.bashrc \
    && if [ "${WS_SHELL}" = "zsh" ]; then \
        /opt/ws-image/zsh/install_dev_shell.sh && echo "${hook}" >> ~/.zshrc; \
    fi

ENTRYPOINT ["/usr/local/bin/ws-entrypoint"]
CMD ["/bin/sh", "-c", "exec \"${WS_SHELL}\" -l"]
