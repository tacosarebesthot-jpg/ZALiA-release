# ZALiA — GameMaker 2026 Port

An **unofficial fork** of [**ZALiA** (*Zelda Again: Link is Adventuresome*)](https://github.com/ZA-LiA/ZALiA),
a *Zelda II: The Adventure of Link* fan game by **HoverBat**.

This fork ports the original GameMaker:Studio 1.4 project to **GameMaker LTS 2026**
and adds features on top of it. It is **not** official, and **not** endorsed by or
affiliated with HoverBat, Nintendo, or the ZALiA project.

For the original game and its official builds, go to the upstream repository above.

![Title screen](docs/title.png)

**Version 2.0** — based on upstream ZALiA 1.7.12.02.

[**Join the Discord**](https://discord.gg/FSphHEsu8D) — releases, playtesting, bug reports, and the randomizer community.
[**What changed**](CHANGELOG.md) — version history; the version shows bottom-right of the title screen and answers `!version` in chat.

---

## Download

Current build: **v2.1.18** (2026-12-26). Grab it from the [**Releases**](../../releases)
page (the zips are attached to the release) and unzip it
anywhere. Run `ZALiA.exe`. No installer, no dependencies.

Windows only. Saves and settings are written to `%LOCALAPPDATA%\ZALiA\` — the
folder you unzip to stays untouched, so you can move or replace the game without
losing progress.

**New here?** Read the **[Instruction Manual](MANUAL.md)** — controls, spells,
items, palaces, and how the randomizer works.

- **[What this port adds](FEATURES.md)** — everything on top of HoverBat's original
- **[Twitch chat setup](TWITCH_SETUP.md)** — VS CHAT mode, options, and which
  account to connect
- **[Chat command list](COMMANDS.md)** — the page to link your viewers; always matches the current build

---

## What this port adds

The randomizer (items, spells, town locations, palace layouts, enemy spawns, the
in-game hints) is **HoverBat's**, and so is everything else in the game itself. See
[FEATURES.md](FEATURES.md) for the line between his work and this port's. This port adds:

| | |
|---|---|
| **Stream tracker** | a browser page sized for OBS — every item, spell, container and key, in five themes |
| **Twitch integration** | chat can trigger in-game effects, including stealing your items |
| **Jukebox** | browse and play every track in the game; order, shuffle or repeat |
| **2-player co-op (experimental)** | a second controller drives a fairy helper with Link's sword; unfinished, off by default, not in active development |
| **Display options** | smooth / sharp / pixel-perfect / crisp-fill / CRT / scanlines, fullscreen, window scale |
| **Controllers** | full gamepad support, calibration wizard, rebindable controls |
| **Quality of life** | low-HP beep, death counter, hint-NPC map markers, boulder compass labels |
| **Graveyard and grudges** | the game over screen counts your deaths as crosses, a cross stands in each room where Link died, and an enemy that keeps killing him gets a name and hits harder |
| **Chat mood and run card** | a face shows whether chat is being nice or mean; after the ending, two panels sum up your run and your chat |
| **Chat voice** | `!say` has the Windows voice read chat out (off by default) |
| **Helpers only** | one switch and chat can only help |
| **Stream strips** | see-through 1920 x 1080 tracker overlay (`/tracker?strips=1` or `?strips=2`) |
| **Small touches** | skip to another song from the same area (Page Up / Down), Navi flies past while she talks |

---

## Screens

| | |
|---|---|
| ![Town](docs/town.png) | ![Great Palace](docs/great-palace.png) |
| A town in Western Hyrule | The Great Palace |
| ![Palace](docs/palace.png) | ![Randomizer settings](docs/rando-settings.png) |
| A palace with randomized dungeon tilesets (HoverBat's randomizer) | Per-seed randomizer settings, shown at file select |
| ![Graveyard](docs/graveyard.png) | ![Nemesis](docs/room-grave-nemesis.png) |
| Game over: one cross per death, a statue per hundred | A room grave, and a Moblin that earned a name |
| ![Run card](docs/run-card.png) | ![Chat mood](docs/chat-mood.png) |
| After the ending: what chat did to you | Chat mood, bottom left, and its reward |
| ![Stream strips](docs/strips.png) | ![Twitch options](docs/twitch-options.png) |
| Tracker strips over the game (`?strips=2`) | TWITCH OPTIONS with HELPERS ONLY |

---

## Companion pages

The game runs a small web server on `127.0.0.1:8777` and serves its own companion
pages. **Loopback only** — it is not reachable from your network, and nothing is
sent anywhere.

Open them from **OPTIONS → TWITCH OPTIONS → COMPANION PAGES**, or point a browser at:

| Page | Address |
|---|---|
| Tracker | `http://127.0.0.1:8777/tracker` |
| Jukebox | `http://127.0.0.1:8777/jukebox` |
| Twitch setup | `http://127.0.0.1:8777/twitch` |
| Stream overlay strips | `http://127.0.0.1:8777/tracker?strips=1` (`?strips=2` for the new icons and animations), Browser Source at 1920 x 1080 |

### Using the tracker in OBS

Add a **Browser Source**, set the URL to `http://127.0.0.1:8777/tracker?obs=1`,
and size it around **460 px wide**. `?obs=1` drops the page background so it
composites over gameplay. Add `&theme=NAME` to pick a theme.

---

## Twitch chat commands

Open the Twitch setup page, sign in on twitch.tv when prompted, and turn
**CHAT COMMANDS** on. Your token is stored locally in `%LOCALAPPDATA%\ZALiA\` and
is never displayed or transmitted anywhere else.

Viewers type commands in your chat to affect your run — healing, hindering, or
stealing an item and giving it back a while later. Effect duration and cooldown
are configurable on the setup page. The same OPTIONS → TWITCH OPTIONS page also holds
**CHAT JOKES** (town folk talk like chat) and **CHECKPOINTS** (rolling save copies).
**[COMMANDS.md](COMMANDS.md)** is the full command list, written for viewers: link it in your
chat or panels. It is checked against the game code before every release, so it is never
behind the build. [TWITCH_SETUP.md](TWITCH_SETUP.md) covers connecting and the options.

Sending a bug report? Double-click **GRAB_LOGS.bat** in the game folder: it zips your
logs, saves and marked spots to your desktop. That is the folder we need, not the game.

---

## Dev mode

The game ships with its development tools present but **switched off**, so players
cannot wander into a palette editor or a room sweep by accident.

To turn them on, either:

- enter **B B A A UP DOWN UP DOWN** on the title screen (that session only), or
- create an empty file named `dev_unlock.txt` in `%LOCALAPPDATA%\ZALiA\`
  (permanent, until you delete it)

Delete the file to switch them back off. Dev mode is unsupported — it exists for
debugging, and it is entirely possible to break your own save with it.

---

## Community

[**Discord**](https://discord.gg/FSphHEsu8D) — where releases get announced, playtest builds
go out, and bugs get reported.

The Zelda II channels are hidden until you opt in: open `#get-zelda-access` and
press the **Zelda II** button. Then:

| Channel | For |
|---|---|
| `#z2-announcements` | release notes |
| `#zalia-gm2026-port` | download links for the current build |
| `#z2-general` | talk about the port, ideas, questions |
| `#z2-bug-reports` | bugs, with your `GRAB_LOGS` zip and screenshots |
| `#zalia-playtest` | test builds before they go public |
| `#donations` | if you want to support the work |

---

## Credits

### The game

**[HoverBat](https://github.com/ZA-LiA/ZALiA)** — creator of ZALiA. All of the
original design, code, and the GML translation of *Zelda II*'s assembly are his
work. This port would not exist without it. See [LICENSE](LICENSE).

### This port

- **GAINEY** — GameMaker 2026 port, additional features
- **LANEAGE** — design ideas and playtesting

### Built with

- **GameMaker Studio** — YoYo Games
- **Tiled Map Editor** — Thorbjørn Lindeijer
- **Palette Swapper** — [Pixelated Pope](https://github.com/PixelatedPope)
- **GMSched** — [Skyfloogle](https://github.com/Skyfloogle)

### Music and sound

- **BroomieTunes**
- **Isabelle Chiming** — VRC6 OST
- **Nikos8BitStereo** — NikoTengoku
- **Wyng** — orchestral soundtrack
- **Koji Kondo** — original *Zelda* audio

Additional arrangements included in this port are the work of their respective
composers and arrangers. Original *Zelda II* and *Super Mario Bros.* compositions
are by **Akito Nakatsuka** and **Koji Kondo** for Nintendo.

### Sprite work

Item and HUD sprites used by the companion tracker are ripped from the original
*Zelda II* by **Mister Mike**, via
[The Spriters Resource](https://www.spriters-resource.com/nes/). ZALiA-specific
item sprites were exported from the game's own palette shader. The MK2 Toasty head
is from **MICA**'s Portal stage sheet and the yell from **Rapidkirby3k**'s MK2 arcade
sound set, both on The Spriters / Sounds Resource; the arcade splash art is our own rip.

### HoverBat's patrons

WOLFZEN 'XIB' SKIIGH · CAPTAIN BOZO · GUARDIAN · BLACKMAGE14 · X570 BELMONT ·
TECHTONIC IMPROV · ROBIN AM · KOEBI · FLUFFY TAIL · REINEKE · JERBERJER · DRALKKIN ·
JACOB THE MOO · ATOMIC DRACULA · AARON · ZABII

### HoverBat's special thanks

PATRICK · ERIN · VINNY · SCHMIDTTYGAMES · TRAILZ · ALTERNA4091 · SOPHILAUTIA ·
BROOMIETUNES · ANARKHYA · STEEL CRESCENTS · the Link Is Adventuresome community

### Support the port

[**Join the Discord**](https://discord.gg/FSphHEsu8D) for builds, playtesting and bug reports.
[**Support gainey on Patreon**](https://www.patreon.com/cw/gainey666) if the port is worth something to you.

### 2026 port patrons and donators

**LANEAGE** · **DOW_PY72O** (cumqueefador) · **(DR)MR.Munib**

### 2026 port special thanks

**LANEAGE** · **DOW_PY72O** (cumqueefador) · **(DR)MR.Munib** ·
**Claude** (Anthropic), who wrote the 2026 rounds at gainey's direction · Laneage's Twitch chat, for every idea in the command list

### Original *Zelda II: The Adventure of Link* staff — Nintendo, 1987

**Director** Tadashi Sugiyama, Yasuhisa Yamamura ·
**Designer** Kazunobu Shimizu ·
**Sound** Akito Nakatsuka ·
**Programmers** Kazuaki Morita, Tatsuo Nishiyama, Shigehiro Kasamatsu,
Yasunari Nishida, Toshihiko Nakago

All of the above are preserved in the in-game ending credits.

---

## License

The original code is HoverBat's and is redistributed under the terms in
[LICENSE](LICENSE), which are preserved unchanged.

*Zelda II: The Adventure of Link* and all related characters, names and marks are
trademarks of **Nintendo**. This is a non-commercial fan project, is not affiliated
with or endorsed by Nintendo, and is not sold. No Nintendo ROM is included or
required.

---

**ZALiA 2.0** &middot; [Download](https://github.com/tacosarebesthot-jpg/ZALiA-release/releases/latest) &middot; [Manual](MANUAL.md) &middot; [What this port adds](FEATURES.md) &middot; [Twitch setup](TWITCH_SETUP.md) &middot; [Chat commands](COMMANDS.md) &middot; [Discord](https://discord.gg/FSphHEsu8D) &middot; [Patreon](https://www.patreon.com/cw/gainey666) &middot; [Changelog](CHANGELOG.md)
