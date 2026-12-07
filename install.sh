#!/usr/bin/env bash
set -euo pipefail

. /etc/os-release
if [[ $ID != debian || $VERSION_ID != 13 || $(uname -m) != x86_64 ]]; then
    printf '%s\n' 'The installer requires Debian 13 on x86-64.' >&2
    exit 1
fi

elevate=()
if (( EUID != 0 )); then
    elevate=(sudo)
fi

"${elevate[@]}" apt-get update
"${elevate[@]}" env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    ca-certificates curl dbus ffmpeg libasound2t64 libgl1 libglx-mesa0 \
    libgnutls30t64 libnss3 libpulse0 libvulkan1 libxcursor1 libxi6 libxinerama1 \
    libxrandr2 libxrender1 libxss1 libxtst6 mesa-vulkan-drivers msitools \
    novnc openssl python3 tini util-linux vulkan-tools websockify \
    x11-utils x11vnc xauth xdotool xfonts-base xvfb
