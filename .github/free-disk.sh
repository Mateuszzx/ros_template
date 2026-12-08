#!/usr/bin/env bash
# GitHub-hosted runners keep large unused SDKs on a small disk. The workspace
# image build fails once that disk is full, including while the runner writes
# its own log. Run this before `just image`.
set -euo pipefail

sudo rm -rf \
    /usr/share/dotnet \
    /usr/local/lib/android \
    /opt/ghc \
    /usr/local/share/powershell \
    /usr/share/swift \
    /usr/local/.ghcup \
    /usr/lib/jvm \
    /opt/hostedtoolcache \
    /usr/local/share/boost \
    /opt/microsoft \
    /usr/local/graalvm \
    /usr/local/lib/node_modules \
    /usr/lib/firefox \
    /usr/local/share/chromium \
    /usr/share/az_* \
    /opt/az

sudo apt-get clean
sudo rm -rf /var/lib/apt/lists/*

if command -v docker >/dev/null 2>&1; then
    docker system prune --all --force --volumes || true
fi

df -h /
