# Bedrock No GPU

## Minecraft pour Windows en GDK

`bedrock-gdk` prépare BedrockOnLinux 3.0.0 avec WineGDK sur x86-64 et force le pilote Vulkan logiciel Mesa lavapipe. Le binaire Windows s’exécute sur le CPU x86-64 hôte. Cette voie évite la traduction ARM utilisée dans la démonstration Android ci-dessous.

Sur Debian 13, installer les dépendances hôtes avec le compte administrateur.

```bash
sudo apt-get update
sudo apt-get install ca-certificates curl dbus ffmpeg mesa-vulkan-drivers \
  msitools openssl python3 vulkan-tools x11-utils x11vnc xauth xdotool xfonts-base xvfb \
  novnc websockify
```

```bash
./bedrock-gdk bootstrap
BEDROCK_GDK_SIZE=1280x800 ./bedrock-gdk screen
```

Dans d’autres terminaux, lancer `./bedrock-gdk viewer` et `./bedrock-gdk store-login`. Utiliser le compte Microsoft qui possède Minecraft pour Windows dans la fenêtre de connexion. Sur un VPS, accéder au visualiseur par le tunnel SSH décrit ci-dessous. Le téléchargement respecte la licence Microsoft du compte.

```bash
./bedrock-gdk setup --mc release
./bedrock-gdk tune vulkan
./bedrock-gdk play
```

`setup --mc release` sélectionne la version stable la plus récente du catalogue du lanceur. Au moment du test, son index listait **1.26.65.1** en tête. L’installation initiale télécharge aussi WineGDK et le runtime Steam. Après la connexion, on peut relancer `screen` avec sa taille par défaut de 960 × 540 pour limiter le nombre de pixels calculés. `BEDROCK_GDK_THREADS` règle le nombre de threads Mesa et le cache de shaders est réutilisé entre les lancements. `renderer`, `input`, `capture` et `record` restent utilisables depuis la CLI.

`tune vulkan` désactive le ray tracing. Pour comparer à l’autre moteur fourni par BedrockOnLinux, `tune opengl` sélectionne le moteur de compatibilité au lancement suivant. Pour mesurer la fluidité, garder le même monde et la même résolution, sélectionner les graphismes simples et régler la distance de rendu à quatre chunks dans Minecraft.

Dans l’affichage Xvfb du projet, le script utilise l’option documentée `BOL_ALLOW_UNSAFE_GPU=1` de BedrockOnLinux pour autoriser le rendu logiciel intentionnel. `renderer` doit indiquer `PHYSICAL_DEVICE_TYPE_CPU`. Le [test Direct3D 12](captures/rendu-gdk.txt) a vérifié la création d’un périphérique, le rendu dans une image de 960 × 540 et la relecture du pixel calculé par le CPU. Le paquet GDK 1.26.65.1 est chiffré et le lanceur demande une licence à l’installation. Le client GDK reste à valider en jeu. [Essai Windows de Minecraft](https://www.minecraft.net/fr-fr/free-trial)

[BedrockOnLinux et ses prérequis](https://github.com/Wyze3306/BedrockOnLinux)

## Démo Windows sans compte sur CPU

La leçon officielle de **Minecraft Education v26.34** tourne en jeu avec WineGDK, Direct3D 12, vkd3d-proton et Mesa lavapipe. Ce test utilise le client Windows x86-64 de Minecraft Education. Le jeu commercial GDK utilise son propre paquet Microsoft. [Téléchargement officiel Minecraft Education](https://education.minecraft.net/en-us/get-started/download)

```bash
./bedrock-gdk bootstrap
./bedrock-gdk engine
./bedrock-gdk edu-setup
./bedrock-gdk screen
```

Dans un deuxième terminal, lancer `./bedrock-gdk edu-play`. Si la fenêtre Microsoft s’ouvre au premier démarrage, interrompre la commande et la relancer pour retrouver l’écran d’accueil avec **Try a demo lesson**. Choisir cette option, accepter les conditions de la démo, puis ouvrir **Start Lesson → Hour of AI: Field Agent → Create World**. Le jeu télécharge la leçon à la première ouverture.

Dans un troisième terminal, utiliser `./bedrock-gdk input`, `./bedrock-gdk capture` ou `./bedrock-gdk viewer` pour piloter ou afficher la session.

`edu-setup` vérifie le SHA-256 de l’installateur Microsoft 1.26.3400.0 et extrait le jeu dans `.gdk/education`. Prévoir 4,5 Go d’espace libre pour décompresser l’installateur. `edu-play` garde un préfixe Wine distinct du client commercial et règle les graphismes sur le mode simple, cinq chunks et MSAA désactivé au premier lancement. L’option `BEDROCK_GDK_SIZE` de `screen` reste disponible pour réduire la résolution.

Le VPS de test disposait d’un quota de quatre vCPU. Une rotation de caméra dans la leçon à 960 × 510 a donné 28,6 à 30,6 images différentes par seconde dans la capture X11. À 640 × 360, les passages ont donné 29,2 et 35,8. [Capture en jeu](captures/education-en-jeu.png) · [Vidéo](captures/education-partie.mp4) · [Protocole et relevés](captures/education-mesures.txt)

## Démonstration Android

Lance Minecraft Trial pour Android sur Debian 13 x86-64, dans un affichage virtuel Xvfb. QEMU user traduit le binaire ARM64 et Mesa llvmpipe calcule le rendu OpenGL ES sur le CPU. Le jeu peut être piloté depuis le terminal ou affiché dans un navigateur avec noVNC.

Le script installe la version 1.21.51 de l’essai gratuit de Mojang avec `mcpelauncher`. Il télécharge l’archive depuis APKPure, contrôle son SHA-256 et vérifie la signature de chaque APK. Il vérifie aussi le SHA-256 de l’AppImage publiée par le lanceur. L’installation se fait dans `.runtime` sous le compte qui lance le jeu.

## Sur le VPS

Sur une Debian 13 minimale, installer les outils et bibliothèques hôtes une fois, avec le compte administrateur.

```bash
sudo apt-get update
sudo apt-get install ca-certificates curl default-jre-headless ffmpeg openssl \
  python3 xauth x11-utils xfonts-base xvfb x11vnc
```

Le téléchargement du jeu fait environ 459 Mo. Les dépôts Debian configurés doivent fournir les paquets `amd64` et `arm64`.

```bash
./bedrock setup
./bedrock run
```

Garder `run` actif pendant la session. Le journal est dans `.runtime/session/game.log`. Le monde et les réglages sont conservés dans `.runtime/profile`. Pour utiliser un autre répertoire, définir `BEDROCK_STATE_DIR` de la même façon dans tous les terminaux.

Au premier lancement, ouvrir `Open main menu`, puis `Play` → `Create New` → `Create New World` → `Create`. Accepter le message sur le stockage local s’il apparaît. Attendre l’affichage du formulaire de création avant de cliquer sur `Create`. Le panorama peut rester seul à l’écran pendant son chargement. Sur les quatre vCPU du test, le premier monde a pris environ cinq minutes à afficher son terrain après le clic sur `Create`.

## Depuis un deuxième terminal

```bash
./bedrock renderer
./bedrock capture menu.png
./bedrock input mousemove 160 305 sleep 0.4 mousedown 1 sleep 0.25 mouseup 1
./bedrock input keydown w sleep 2 keyup w
./bedrock input mousemove_relative -- 80 0
./bedrock capture monde.png
./bedrock record partie.mp4 8
```

`input` transmet les arguments à `xdotool`. L’exemple clique sur le bouton `Create` du formulaire en 960 × 540. Faire une capture pour repérer les boutons et attendre entre les écrans. `w` avance avec les commandes QWERTY par défaut, `space` saute et `Escape` ouvre le menu de pause. `renderer` doit indiquer `llvmpipe` et `Accelerated: no`.

Par défaut, le jeu tourne en 960 × 540. Pour libérer du temps CPU, arrêter le client puis lancer `BEDROCK_WIDTH=640 BEDROCK_HEIGHT=360 ./bedrock run`. `BEDROCK_RENDER_THREADS` règle le nombre de threads llvmpipe et `BEDROCK_DISPLAY` le numéro d’affichage X11.

## Depuis un navigateur

Lancer `./bedrock viewer` pendant que le jeu tourne. Sur le poste depuis lequel tu joues, ouvrir un tunnel SSH vers le VPS.

```bash
ssh -N -L 3000:127.0.0.1:3000 utilisateur@vps
```

Ouvrir ensuite `http://localhost:3000/vnc.html?autoconnect=1&resize=scale`. Le serveur VNC et le visualiseur écoutent sur la boucle locale par défaut. Sur Codex Cloud, `BEDROCK_WEB_BIND=0.0.0.0 ./bedrock viewer` permet de passer par le portail HTTP privé de cet environnement. Sur un VPS ordinaire, garder la valeur par défaut et utiliser le tunnel SSH.

## Périmètre de l’essai

L’essai Android est limité à une session locale en survie avec la durée fixée par Mojang. La session testée désactive l’audio et la capture vidéo n’inclut pas le son. La fluidité dépend du processeur, de la résolution et de la distance d’affichage.

La [capture en jeu](captures/en-jeu.png), la [vidéo de dix secondes](captures/partie.mp4) et le [journal du rendu CPU](captures/rendu-cpu.txt) proviennent de la session sur le VPS.

- [Essai gratuit de Minecraft](https://www.minecraft.net/fr-fr/free-trial)
- [Client Linux mcpelauncher](https://github.com/minecraft-linux/mcpelauncher-manifest)
- [Archive utilisée pour le test](https://apkpure.com/minecraft-trial-game/com.mojang.minecrafttrialpe/download/1.21.51.01)
