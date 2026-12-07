#!/usr/bin/env bash
set -euo pipefail
umask 077

state=$1
project=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
trial_url='https://d.apkpure.com/b/XAPK/com.mojang.minecrafttrialpe?versionCode=972105101&nc=arm64-v8a'
trial_hash=31e8882d7fa23db41bf45f77fb0b25577f48562c57f53878968be7a05e072c80
mojang_cert=31be40096f931cd7f11d5e262d2b2c437c44385fb4ecbc1013d95a7435816f9c
launcher_url=https://github.com/minecraft-linux/mcpelauncher-manifest/releases/download/nightly/Minecraft_Bedrock_Launcher-sdl3-arm64-v1.0.0.1084.AppImage
launcher_hash=35cf2abec3832d23c2873884b5ddbde1f504dfaf3d41cc55c31f8e13b3e60143

if [[ $(uname -m) != x86_64 ]] || ! (/bin/bash -c '. /etc/os-release; [[ $ID == debian && $VERSION_ID == 13 ]]'); then
    printf '%s\n' 'Ce script d’installation cible Debian 13 x86-64.' >&2
    exit 1
fi
for tool in apt-get curl dpkg-deb ffmpeg flock java openssl python3 sha256sum xauth xdpyinfo; do
    command -v "$tool" >/dev/null || { printf 'Commande manquante %s\n' "$tool" >&2; exit 1; }
done

mkdir -p -- "$state/downloads"
exec 9>"$state/run.lock"
flock -n 9 || { printf '%s\n' 'Arrêter le client avant l’installation.' >&2; exit 1; }
if [[ -f $state/install/ready ]]; then
    printf '%s\n' 'Bedrock No GPU est déjà installé.'
    exit 0
fi

work=$(mktemp -d -- "$state/.setup.XXXXXX")
trap 'rm -rf -- "$work"' EXIT

download() {
    local url=$1 hash=$2 file=$state/downloads/$3
    if [[ ! -f $file ]] || ! printf '%s  %s\n' "$hash" "$file" | sha256sum -c --status; then
        curl --fail --location --retry 2 --max-time 300 --output "$file.part" "$url"
        printf '%s  %s\n' "$hash" "$file.part" | sha256sum -c
        mv -f -- "$file.part" "$file"
    fi
}

apt_fetch() {
    local architecture=$1 cache=$work/apt-$1
    shift
    mkdir -p -- "$cache/lists/partial" "$cache/archives/partial"
    local -a opts=(
        -o "APT::Architecture=$architecture" -o "APT::Architectures::=$architecture"
        -o "Dir::State::lists=$cache/lists" -o "Dir::Cache=$cache"
        -o "Dir::Cache::archives=$cache/archives" -o "APT::Sandbox::User=$(id -un)"
        -o Acquire::Languages=none
    )
    apt-get "${opts[@]}" update
    if [[ $architecture == amd64 ]]; then
        (cd -- "$cache/archives" && apt-get "${opts[@]}" download "$@")
    else
        touch -- "$cache/status"
        apt-get "${opts[@]}" -o "Dir::State::status=$cache/status" \
            --download-only --no-install-recommends -y install "$@"
    fi
}

extract_debs() {
    local package
    for package in "$work/apt-$1/archives/"*.deb; do
        dpkg-deb -x "$package" "$work/$2"
    done
}

apt_fetch amd64 qemu-user binutils-aarch64-linux-gnu binutils-common libjansson4 libsframe1 \
    xvfb xserver-common xdotool libxdo3 apksigner libapksig-java \
    x11vnc libvncserver1 libvncclient1 libavahi-compat-libdnssd1 liblzo2-2 novnc \
    websockify python3-websockify
extract_debs amd64 sys
apt_fetch arm64 libc6 libstdc++6 libegl1 libgles2 libgl1 libglx-mesa0 libegl-mesa0 \
    libgl1-mesa-dri libx11-6 libxext6 libxi6 libxrandr2 libxfixes3 libxcursor1 \
    libxkbcommon0 libasound2t64 libpulse0 libudev1 libdbus-1-3 mesa-utils-bin
extract_debs arm64 arm
ln -s -- usr/lib "$work/arm/lib"
LD_LIBRARY_PATH="$work/sys/usr/lib/x86_64-linux-gnu" \
    "$work/sys/usr/bin/aarch64-linux-gnu-as" -o "$work/qemu-fcntl.o" "$project/qemu-fcntl.S"
LD_LIBRARY_PATH="$work/sys/usr/lib/x86_64-linux-gnu" \
    "$work/sys/usr/bin/aarch64-linux-gnu-ld" -shared -o "$work/qemu-fcntl.so" \
    "$work/qemu-fcntl.o" -L "$work/arm/usr/lib/aarch64-linux-gnu" -l:libc.so.6

download "$launcher_url" "$launcher_hash" launcher.AppImage
download "$trial_url" "$trial_hash" trial-1.21.51.xapk
chmod u+x -- "$state/downloads/launcher.AppImage"

qemu=$work/sys/usr/bin/qemu-aarch64
(cd -- "$work" && "$qemu" -L "$work/arm" "$state/downloads/launcher.AppImage" --appimage-extract >/dev/null)
mv -- "$work/squashfs-root" "$work/launcher"

mkdir -p -- "$work/apks" "$work/game"
python3 - "$state/downloads/trial-1.21.51.xapk" "$work/apks" <<'PY'
from pathlib import Path
import shutil
import sys
import zipfile

with zipfile.ZipFile(sys.argv[1]) as archive:
    for member in archive.namelist():
        if member.endswith('.apk') and Path(member).name == member:
            with archive.open(member) as source, (Path(sys.argv[2]) / member).open('xb') as target:
                shutil.copyfileobj(source, target)
PY

for apk in "$work/apks/"*.apk; do
    signer=$(java -jar "$work/sys/usr/share/java/apksigner.jar" verify --print-certs "$apk")
    if ! grep -Fxq "Signer #1 certificate SHA-256 digest: $mojang_cert" <<<"$signer"; then
        printf 'Signature Mojang introuvable pour %s\n' "$apk" >&2
        exit 1
    fi
done

base=$work/apks/com.mojang.minecrafttrialpe.apk
[[ -r $base ]]
splits=()
for apk in "$work/apks/"*.apk; do
    [[ $apk == "$base" ]] || splits+=("$apk")
done
# The last APK supplies AndroidManifest.xml. Keep the Mojang base manifest.
"$qemu" -L "$work/arm" -E "LD_LIBRARY_PATH=$work/arm/usr/lib/aarch64-linux-gnu:$work/launcher/usr/lib" \
    "$work/launcher/usr/bin/mcpelauncher-extract" "${splits[@]}" "$base" "$work/game"
if [[ -d $work/game/assets/assets ]]; then
    mv -- "$work/game/assets/assets" "$work/install-assets"
    cp -anl -- "$work/install-assets/." "$work/game/assets/"
    mv -- "$work/install-assets" "$work/game/assets/assets"
fi
[[ -r $work/game/lib/arm64-v8a/libminecraftpe.so && -r $work/game/assets/assets/bootstrap.json ]]

mkdir -- "$work/install"
mv -- "$work/"{sys,arm,launcher,game,qemu-fcntl.so} "$work/install/"
touch -- "$work/install/ready"
mv -T -- "$work/install" "$state/install"
printf '%s\n' 'Installation terminée. Démarrer avec ./bedrock run.'
