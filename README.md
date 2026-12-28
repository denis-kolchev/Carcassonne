<p align="center"> 
	<img alt="carcassonne logo" src="src/main/resources/splash@200pct.png?raw=true" width="500">
</p>

[![CI status](https://github.com/tsaglam/Carcassonne/actions/workflows/build.yml/badge.svg)](https://github.com/tsaglam/Carcassonne/actions)
[![Latest Release](https://img.shields.io/github/release/tsaglam/Carcassonne.svg)](https://github.com/tsaglam/Carcassonne/releases/latest)
[![GitHub commit activity](https://img.shields.io/github/commit-activity/y/tsaglam/Carcassonne)](https://github.com/tsaglam/Carcassonne/pulse)
[![License](https://img.shields.io/github/license/tsaglam/Carcassonne?color=informational)](https://github.com/tsaglam/Carcassonne/blob/main/LICENSE)

This is a slightly adapted, digital version of the board game Carcassonne. <br>
Carcassonne is a tile-based board game in a medieval setting created by [Klaus-Jürgen Wrede](https://www.kjwrede.de/) and published by [Hans im Glück](https://www.hans-im-glueck.de/).
This project implements Carcassonne as an open-source, platform-independent computer game that supports up to five players simultaneously via a shared-screen multiplayer mode. It stays true to Carcassonne's original look and gameplay while making some changes, such as new tiles and minor tweaks to the emblems. It currently includes the complete main game, some features from extensions, and some entirely new functionality.
The official rules can be found here: [Part 1](https://images.zmangames.com/filer_public/d5/20/d5208d61-8583-478b-a06d-b49fc9cd7aaa/zm7810_carcassonne_rules.pdf), [Part 2](https://images.zmangames.com/filer_public/14/af/14af825c-9879-42b8-851d-35ce41df7767/carcassonne-supplement.pdf).
This is my personal project I work on (infrequently) whenever I have time available.
Development started in 2016, and since then, this computer game has been an ongoing project...

<p align="center">
	<img alt="a screenshot of the game" src="preview.jpg?raw=true" width="850">
</p>

### More Information
For more information about the board game, this computer game implementation, or the technical details behind this project, check out the [wiki page](https://github.com/tsaglam/Carcassonne/wiki).

### Latest Release
The latest release can be found [here](https://github.com/tsaglam/Carcassonne/releases/latest), and all releases can be found [here](https://github.com/tsaglam/Carcassonne/releases).

### SwiftUI on macOS

On macOS 14 or later, install Xcode 15 or later and a JDK 25 or later. Open
`Package.swift` in Xcode, select Carcassonne and My Mac, then press ⌘R.
From the repository root you can also run `swift run Carcassonne` or
`swift test` for the engine integration test.

This development client uses the source checkout. Each round launches
`macOS/engine.sh`, which compiles the Java controller into a temporary directory
and runs it headlessly. SwiftUI reads the existing tile images from the checkout.
The Maven application still uses Swing.

Open **Игра → Настройки партии…** (⌘,) to customize players, bot behavior,
board dimensions, scoring, meeple rules and the tile distribution. Settings
are saved locally and applied when the next round starts.

Drag the board to pan, use the slider to zoom and press the left or right
arrow to rotate the selected tile. Hover over a highlighted square for a preview.
Click to place the tile, then choose a meeple position or press Space to pass.

### Network play (SwiftUI macOS client)

The start screen now includes **Сетевая игра**. It supports 2–5 players,
including bots, using a host-authoritative TCP connection like the networking
architecture in City-Building-Card-Game. Only the host runs the Java engine;
guests receive snapshots, including scoring events and the final score table.

1. On the host, choose the player count. Player 1 is the host; set other seats
   to **Человек** for remote guests or choose a bot difficulty. Choose the rules
   and deck before opening the room.
2. Enter your name and select **Создать комнату**. The default TCP port is
   **47825**. Share an address displayed in the lobby and the port with guests.
3. Guests enter their names, the host address and port, then select **Войти**.
   Their local rule/deck settings do not affect the host's game.
4. Once all human seats are occupied, the host selects **Начать партию**.
   Each computer controls only its own player. Only the host can end the round
   and trigger final scoring.

Use the same LAN or a trusted VPN. Direct internet connections require a
reachable host address and TCP port forwarding/firewall configuration; there
is no public lobby, relay or automatic NAT traversal. This protocol is separate
from City-Building-Card-Game and is currently implemented only in the SwiftUI
client, not the Swing application. All players should use the same version.

On connection loss, further human moves pause until the guest chooses
**Подключиться снова**. Their seat and complete game state are restored using
an in-memory reconnect token. Keep the guest app/room open to retain it.
Leaving the room or quitting the app discards that token. If a guest cannot
return, the host can finish the round with final scoring. There is no host
migration or automatic bot replacement. A bot move already running may finish
before the pause takes effect.

`swift test --filter NetworkTests` includes a real TCP test with a host and two
guests, command authorization, placement, reconnection and final scoring.
The socket test is explicitly skipped when the execution sandbox denies
listening with `EPERM`; run it locally in Xcode or a terminal with network access.
Protocol framing and engine-backed command validation are tested separately.

### Download & Run
Download the file for your system from the [latest release](https://github.com/tsaglam/Carcassonne/releases/latest). The installers bring their own Java runtime:
 - **macOS** (Apple Silicon): open the `.dmg` and drag Carcassonne onto Applications.[^macos]
 - **Windows**: run the `.msi`.[^windows]
 - **Linux** (Debian, Ubuntu): install the `.deb` for your processor.
 - **Any system** with [Java 25](https://www.oracle.com/de/java/technologies/javase-downloads.html) or newer: run the `.jar`.

### Feedback & Suggestions
If you have any feedback on the game or if you have suggestions for new features, just let me know (or open up a new issue)!

[^macos]: The app is not signed, so macOS blocks the first launch. Allow it under *System Settings → Privacy & Security → Open Anyway*.
[^windows]: It installs Carcassonne for your user only, with a Start menu entry and a desktop shortcut. The installer is not signed, so if SmartScreen warns, choose *More info → Run anyway*.
