# ros_template

A ROS 2 workspace in one repository: the packages, the Docker image and the
tooling. One Dockerfile serves every device; what differs per device (base
image, packages to build, launch file to start) is a small file in `devices/`.

The image installs every dependency the packages declare and builds the
third-party repositories listed in `deps.repos`, so building the workspace in
the container needs no network, no `vcs import` and no `rosdep install`.

## Quick start

The host needs Docker with the Compose plugin and [`just`](https://just.systems).
A GPU device also needs the NVIDIA Container Toolkit.

```bash
just setup    # choose this machine's device (detected: pc, pc-gpu, rpi, jetson)
just image    # build the image with all dependencies
just up       # start the container
just build    # build the workspace
just start    # start the device's default launch
```

`just` without arguments lists every command.

## Layout

```
project.env        project name, ROS distro, RMW, domain ID, shell
devices/           <device>.env and an optional <device>.compose.yaml
deps.repos         third-party source repositories, built into the image
compose.yaml       the container, the same for every device
docker/            Dockerfile, requirements.txt, entrypoint, zsh setup
.github/           CI workflow and Dependabot
tools/host/        scripts run on the host (called by the justfile)
tools/bin/         ws-* scripts run in the container
tools/shell/       commands of the interactive shell
tools/git-hooks/   git hooks, enabled by `just setup`
ruff.toml, ty.toml, .clang-tidy, .pre-commit-config.yaml, .editorconfig
                   settings of the code checks and of the editor
config/            Cyclone DDS and internet-forward templates; local copies from setup
src/               the ROS packages
```

## Devices

| Device   | Machine                  | Base image                | Builds and starts                   |
| -------- | ------------------------ | ------------------------- | ----------------------------------- |
| `pc`     | PC without an NVIDIA GPU | `osrf/ros:*-desktop-full` | everything, `demo_desktop pc.launch.py` |
| `pc-gpu` | PC with an NVIDIA GPU    | `osrf/ros:*-desktop-full` | everything, `demo_desktop pc.launch.py` |
| `rpi`    | Raspberry Pi (arm64)     | `ros:*-ros-base`          | `demo_bringup`, `robot.launch.py`   |
| `jetson` | NVIDIA Jetson (arm64)    | Isaac ROS Dev Base        | `demo_bringup`, `robot.launch.py`   |
| `ci`     | GitHub Actions (amd64)   | `ros:*-ros-base`          | everything (checks only)            |

A device is a file `devices/<name>.env`:

| Variable     | Meaning                                                                       |
| ------------ | ----------------------------------------------------------------------------- |
| `BASE_IMAGE` | Image to build on. ROS is installed from apt if the image does not contain it. |
| `PACKAGES`   | Packages to install dependencies for and to build. Empty means everything.    |
| `LAUNCH`     | Package and launch file that `just start` and the autostart service run.      |

`PACKAGES` takes parts of package names; packages they depend on are included,
both from `src/` and from `deps.repos`. With `PACKAGES="demo_bringup"` the
Raspberry Pi image has neither the desktop packages nor their dependencies.

A device file may also set `ROS_DISTRO` to use another distro than
`project.env` on that device. Compose settings that only one device needs go
in `devices/<name>.compose.yaml`.

`just setup` detects the device from the hardware and stores it in `.device`,
which git ignores, so each machine keeps its own. `just setup <name>` chooses
it by hand. Set `WS_DEVICE=<name>` to use another device for one command.
Values in an optional `.env` override both `project.env` and the device file
on this machine only.

`just setup` also copies local config from templates (gitignored):

- `config/cyclone-dds.xml` — pin the network interface, set `AllowMulticast`
  to `spdp` on Wi‑Fi, or add unicast peers
- `config/forwarding.env` — `WAN_IF` (internet) and `LAN_IF` (toward the robot)

To share this machine's internet with devices on `LAN_IF`:

```bash
# edit config/forwarding.env, then:
just forward on
# on the robot, point the default route at this machine's LAN address
just forward off
```

The rules last until reboot or `just forward off`. Templates are left alone.

To add a device, copy an existing `.env` file and edit it.

### Robot and desktop launches

Split the launch files the way the demo does: `demo_bringup` holds what runs
on the robot (`robot.launch.py`), and `demo_desktop` depends on it and adds
what only a PC runs (`pc.launch.py` includes the robot launch and adds the
listener). Each device then names its own launch in `LAUNCH`, and a robot
device selects only the robot-side package in `PACKAGES`.

### Jetson

The `jetson` device builds on [Isaac ROS Dev Base](https://catalog.ngc.nvidia.com/orgs/nvidia/teams/isaac/containers/ros)
(`nvcr.io/nvidia/isaac/ros:…-arm64-jetpack`): ROS 2 Lyrical plus CUDA, TensorRT
and Triton. The host needs **JetPack 7.2** (Orin or Thor) and the NVIDIA
Container Toolkit. Pulling the base image may need `docker login nvcr.io`.

Isaac ROS application packages are separate: add the ones you use with apt
from NVIDIA's isaac-ros repository, or as source in `deps.repos`. The image
tag is a content hash; bump it in `devices/jetson.env` when you upgrade
Isaac ROS. Older JetPack 6 setups use Isaac ROS 3.x / Humble instead (see the
comments in that file).

### Building an arm64 image on a PC

`WS_DEVICE=rpi just image` builds the Raspberry Pi image on a PC under QEMU
emulation (`docker run --privileged --rm tonistiigi/binfmt --install arm64`
sets that up). It is slow; building on the device itself is usually easier.

The emulated container is good for checking that the image and the packages
build. Nodes do not start in it with Cyclone DDS: QEMU does not support the
multicast socket option Cyclone sets (`set IP_MULTICAST_IF failed`).

## Autostart

On a robot the stack can start at boot:

```bash
just image && just up && just build   # the image and a built workspace
just autostart on                     # install and start the systemd service
just autostart status                 # or: logs, off
```

The service `<project>-stack` runs `just stack`: the device's `LAUNCH` in its
own container, next to the development container. It restarts when the launch
fails. `just stack` runs the same in the foreground.

The service uses the workspace as it is built on the device. After changing
code: `just build`, then `sudo systemctl restart <project>-stack`.

## Dependencies

Declare dependencies in `package.xml`. Two optional files next to it cover what
rosdep has no key for:

- `apt_packages.txt`: apt packages, one per line
- `requirements.txt`: pip requirements

Packages that exist only as source go in `deps.repos`, in the
[vcstool](https://github.com/dirk-thomas/vcstool) format, pinned to a tag or
commit:

```yaml
repositories:
  better_launch:
    type: git
    url: https://github.com/dfki-ric/better_launch.git
    version: v1.6.0
```

`just image` imports these repositories with vcstool, installs their
dependencies with rosdep and builds them into `/opt/ws-deps/install`, which
every shell sources between ROS and the workspace. Then it installs the
dependencies of the packages in `src/`. A workspace package uses a
`deps.repos` package like any other: by naming it in `package.xml`.

`just build` only builds `src/`. It does not run `vcs update`. To change a
third-party pin, edit `version` in `deps.repos` and run `just image` again.

The layers of the image are rebuilt only when their inputs change:
`deps.repos` for the third-party build, the `package.xml`, `apt_packages.txt`
and `requirements.txt` files for the dependencies. Source code changes rebuild
nothing.

Only public repositories work in `deps.repos`: the image build has no SSH
keys.

## Working in the container

`just shell` opens a shell with ROS and the workspace sourced.

| Command                              | What it does                                                    |
| ------------------------------------ | --------------------------------------------------------------- |
| `build [name ...]`                   | Build the device's packages, or the named ones and what they need |
| `clean [name ...]`                   | Remove all build artifacts, or those of the named packages      |
| `lint [name ...]`                    | Check Python with ruff and ty, and C/C++ with clang-tidy        |
| `format`                             | Format Python with ruff and C/C++ with clang-format             |
| `tests [name ...]`                   | Run the package tests                                           |
| `bags on`, `bags off`, `bags`        | Switch rosbag recording of launches, or list the stored bags    |
| `ros2 launch <package> <file>`       | Start a launch; recorded to `.cache/ws/bags` while bags are on  |

The same commands exist as scripts (`ws-build`, `ws-clean`, `ws-lint`,
`ws-format`, `ws-test`, `ws-bags`, `ws-launch`) and as `just` recipes on the
host, where the tests are `just test`.

## Code checks

| Tool         | Checks                          | Settings      |
| ------------ | ------------------------------- | ------------- |
| ruff         | Python lint rules and formatting | `ruff.toml`   |
| ty           | Python types                    | `ty.toml`     |
| clang-tidy   | C/C++                           | `.clang-tidy` |
| clang-format | C/C++ formatting                | defaults      |

`lint` runs ruff, ty and clang-tidy on whole packages and skips `vendor/`.
Build the workspace first: ty finds other workspace packages and generated
messages through the built workspace, and clang-tidy needs the compile
commands the build writes. Defaults are tuned for ROS: ruff keeps the classic
E/F set plus I/B/UP; clang-tidy omits `performance-*` / `clang-diagnostic-*`
noise from SharedPtr callbacks and deprecated ROS headers.

`just lint`, `just format` and the pre-commit hook use the tools from the
image. They work with the development container up, or in a one-shot
container when it is not (`just image` is enough). clang-tidy runs only for
packages that are already built; the others are skipped.

`just setup` also enables a git pre-commit hook. On every commit it runs the
checks in `.pre-commit-config.yaml` on the staged files: ruff, ty,
clang-format and a few file checks. `git commit --no-verify` skips it, and
`git config --unset core.hooksPath` turns it off.

The versions of ruff, ty and pre-commit are pinned in
`docker/requirements.txt`. clang-tidy and clang-format come from the base
image's Ubuntu release.

## CI

GitHub Actions (`.github/workflows/ci.yml`) on every push and pull request to
`main`:

1. ShellCheck on the host and container scripts
2. Free disk space on the runner (`.github/free-disk.sh`)
3. `just setup ci` → `just image` → `just build` → `just lint` → `just test`
4. `pre-commit` on every file

The `ci` device uses `ros:*-ros-base` on amd64 (no desktop-full, no arm64
emulation, no Jetson). Dependabot (`.github/dependabot.yml`) opens weekly PRs
for Actions and for the pins in `docker/requirements.txt`.

### Prebuilt images (GHCR)

When you want a machine to skip `just image`, publish from the Actions tab:
**Publish images** → choose devices (space-separated), e.g. `rpi`, `pc jetson`,
or `rpi pc pc-gpu`.

Images go to `ghcr.io/<owner>/<project>-ws:<device>`.

| Device   | Runner   | Notes                                      |
| -------- | -------- | ------------------------------------------ |
| `rpi`    | arm64    | lean `ros-base`                            |
| `pc`     | amd64    | desktop-full (large)                       |
| `pc-gpu` | amd64    | same image family as `pc`; runtime needs NVIDIA |
| `jetson` | arm64    | Isaac ROS base; set repo secret `NGC_API_KEY` if NGC requires login |
| `ci`     | amd64    | lean image used by CI                      |

Or from a PC:

```bash
WS_DEVICE=rpi just image
WS_DEVICE=rpi just push    # needs: docker login ghcr.io
```

On the device:

```bash
just setup rpi             # or pc / jetson / …
just pull
just up && just build
```

`IMAGE_REGISTRY` defaults to `ghcr.io/<github-owner>` from `origin`. Published
images use uid/gid 1000. After the first push, set the GHCR package to Public
if others should pull without a token.

## Starting a new project

This repository is a [GitHub template](https://docs.github.com/en/repositories/creating-and-managing-repositories/creating-a-repository-from-a-template).
On GitHub: **Use this template** → create the new repository, then clone it.

```bash
# after cloning the new repo:
# 1. Set PROJECT (and optionally ROS_DISTRO) in project.env
# 2. Replace the demo_* packages in src/ with your own
# 3. Point LAUNCH in devices/*.env at your launch files
just setup && just image && just up && just build
```
