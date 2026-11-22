# Commands for the host. They wrap the scripts in tools/host, which read
# project.env and the device selected with `just setup`.
#
# Inside the container (`just shell`) use the shell commands instead:
#   build, clean, format, lint, tests, bags, ros2 launch
#
# deps.repos (vcstool) is applied by `just image`, not by `just build`.
# After changing a pin there, run `just image` again.

# List the recipes
default:
    @just --list --unsorted

# Select this machine's device (detected when omitted) and enable the git hooks
setup device="":
    tools/host/setup {{device}}

# Build the image: vcs import of deps.repos, rosdep, underlay, workspace deps
image *args:
    tools/host/image {{args}}

# Push the local image to the registry (GHCR). On a PC: WS_DEVICE=rpi just image && just push
push:
    tools/host/push

# Pull a prebuilt image and tag it locally (skip `just image` on the Pi)
pull:
    tools/host/pull

# Start the container
up:
    -@xhost +local:docker >/dev/null 2>&1
    tools/host/compose up -d

# Stop and remove the container
down:
    tools/host/compose down

# Open a shell in the container
shell:
    tools/host/exec

# Build the device's packages in src/ (not deps.repos; that is `just image`)
build *packages:
    tools/host/exec ws-build {{packages}}

# Remove all build artifacts, or only those of the packages named
clean *packages:
    tools/host/exec ws-clean {{packages}}

# Run the tests of all packages, or only the ones named
test *packages:
    tools/host/exec ws-test {{packages}}

# Check the code with ruff, ty and clang-tidy (image required; container need not be up)
lint *packages:
    tools/host/exec ws-lint {{packages}}

# Format the Python and C/C++ sources in src/ (image required; container need not be up)
format:
    tools/host/exec ws-format

# Start the device's default launch (LAUNCH in devices/<device>.env)
start:
    tools/host/exec ws-launch

# Start a launch file: just launch demo_desktop pc.launch.py rate:=5.0
launch package file *args:
    tools/host/exec ws-launch {{package}} {{file}} {{args}}

# Run the default launch in a container of its own, without `just up`
stack:
    tools/host/stack

# Start the default launch at boot (systemd): just autostart on | off | status | logs
autostart action="status":
    tools/host/autostart {{action}}

# Share this machine's internet with the robot link: just forward on | off | status
forward action="status":
    tools/host/forward {{action}}

# Run any command with ROS and the workspace sourced: just run ros2 topic list
run +command:
    tools/host/exec ws-run {{command}}

# Turn rosbag recording of launches on or off, or list the stored bags
bags *args:
    tools/host/exec ws-bags {{args}}

# Run docker compose for the selected device: just compose logs -f
compose *args:
    tools/host/compose {{args}}
