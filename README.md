# Bedrock No GPU

Run a real Minecraft client on an x86-64 Linux machine with CPU rendering. The quick start runs the official **Minecraft Education v26.34** demo for Windows through WineGDK, Direct3D 12 and Mesa lavapipe. It opens an interactive desktop in noVNC and offers an account-free lesson.

[Minecraft Education gameplay video](captures/education-partie.mp4) · [In-game screenshot](captures/education-en-jeu.png) · [Benchmark details](captures/education-mesures.txt)

## Quick start on a Debian 13 VPS

Download and extract `bedrock-no-gpu-v0.1.0.tar.gz` from the [release](https://github.com/Wyze3306/BedrockNoGPU/releases/tag/v0.1.0). Run the following in the extracted directory.

```bash
./install.sh
./bedrock-session
```

The installer uses APT and requires root or `sudo`. Allow at least 8 GiB of free disk space for the first run. `bedrock-session` downloads and verifies the launcher and Microsoft installer, then starts Xvfb, the client and noVNC. Keeping the state directory makes subsequent launches reuse the game and Wine installation. Keep the command running for the duration of the session.

On your own computer, forward the viewer port from the VPS.

```bash
ssh -N -L 3000:127.0.0.1:3000 user@vps
```

Open [the viewer](http://127.0.0.1:3000/vnc.html?autoconnect=1&resize=scale). Select **Try a demo lesson**, accept the demo terms and choose **Start Lesson → Hour of AI: Field Agent → Create World**. The first opening downloads the lesson. Right-click inside the world to start it.

## Quick start with Kubernetes

Download `kubernetes.yaml` from the [release](https://github.com/Wyze3306/BedrockNoGPU/releases/tag/v0.1.0). Apply it with a connected `kubectl` in your chosen namespace.

```bash
kubectl apply -f kubernetes.yaml
kubectl rollout status deployment/bedrock-no-gpu --timeout=30m
kubectl port-forward deployment/bedrock-no-gpu 3000:3000
```

Open [the viewer](http://127.0.0.1:3000/vnc.html?autoconnect=1&resize=scale) and follow the same demo steps. Use `kubectl logs -f deployment/bedrock-no-gpu` to follow the initial download. The manifest contains the release scripts and uses the public Debian image, so deployment needs only the file and cluster access.

The cluster needs an amd64 Linux node, a default StorageClass for the 12 GiB claim, outbound access to Debian, GitHub and Minecraft services, and a namespace that permits container root during package installation. The game and viewer run as UID 1000. The viewer listens on pod loopback, and `kubectl port-forward` provides access. The volume keeps the installed game, Wine prefix and shader cache between pod replacements.

## Controls and CPU settings

From a second terminal on the VPS, in the same project directory:

```bash
./bedrock-gdk renderer
./bedrock-gdk input keydown w sleep 1 keyup w
./bedrock-gdk input mousemove_relative -- 36 0
./bedrock-gdk capture screenshot.png
./bedrock-gdk record gameplay.mp4 10
```

In Kubernetes, use `kubectl exec deployment/bedrock-no-gpu -- setpriv --reuid=1000 --regid=1000 --clear-groups /opt/bedrock/bedrock-gdk` followed by the same subcommands. Captures can be written under `/data/state` and copied with `kubectl cp`. To inspect the game log, read `/data/state/education/game.log` in the pod. On a VPS the log is `.gdk/education/game.log` by default.

The default display is 960 × 540 and the demo starts with simple graphics, five chunks of render distance and MSAA off. Set `BEDROCK_GDK_SIZE=640x360` or change `BEDROCK_GDK_THREADS` when starting the session to compare settings. In Kubernetes, set these variables on the deployment. The VPS benchmark observed **28.6–30.6 visible image changes per second** at 960 × 510 with four vCPUs. The two 640 × 360 runs yielded 29.2 and 35.8. Those figures come from X11 capture during camera movement. [Benchmark details](captures/education-mesures.txt)

## Minecraft for Windows GDK

The manual GDK workflow uses BedrockOnLinux 3.0.0 with WineGDK and forces Mesa software Vulkan. It uses a separate Wine prefix from the Education demo. Install the VPS dependencies first.

```bash
./bedrock-gdk bootstrap
./bedrock-gdk engine
BEDROCK_GDK_SIZE=1280x800 ./bedrock-gdk screen
```

Start `./bedrock-gdk viewer` and `./bedrock-gdk store-login` in other terminals. Sign in with an account that has a Minecraft for Windows license. Once signed in, run:

```bash
./bedrock-gdk setup --mc release
./bedrock-gdk tune vulkan
./bedrock-gdk play
```

The launcher selects the current stable release from its catalog. Use `./bedrock-gdk versions` to see the available builds. At the time of the renderer test, the latest catalog entry was **1.26.65.1**. The official package is encrypted and installation requires Microsoft sign-in. Direct3D 12 rendering and pixel readback were verified on the CPU. The commercial GDK gameplay benchmark remains pending. [Renderer evidence](captures/rendu-gdk.txt) · [BedrockOnLinux](https://github.com/Wyze3306/BedrockOnLinux) · [Minecraft trial](https://www.minecraft.net/en-us/free-trial)

## Android trial

The legacy `./bedrock setup` and `./bedrock run` commands run Minecraft Trial **1.21.51** for Android using QEMU user-mode ARM64 translation and Mesa llvmpipe. Install `default-jre-headless` alongside the VPS packages before running setup. The configured Debian repositories must provide amd64 and arm64 packages.

The first world took approximately five minutes to render terrain on the test VPS. The trial uses a local survival session under Mojang's trial time limit. Its video capture has no audio. [Android gameplay](captures/partie.mp4) · [CPU renderer evidence](captures/rendu-cpu.txt)
