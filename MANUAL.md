# ZALiA — Instruction Manual

*Zelda Again: Link is Adventuresome* — GameMaker 2026 Port

**Version 2.0** — based on upstream ZALiA 1.7.12.02.

---

## The Story

Link has awakened in a Hyrule he does not recognise. The crest on his hand burns
again, and the Great Palace stirs in the Valley of Death. Six palaces stand across
two continents, each holding a crystal, each crystal a lock on the seal that keeps
Ganon's servants from returning.

Set a crystal in each palace statue. Then descend into the Great Palace, and face
what waits beneath it.

---

## Getting Started

Run `ZALiA.exe`. Choose a save slot, name your file, and begin.

At the file screen you may start an ordinary quest, or turn on the **Randomizer** —
see [Randomizer](#randomizer) below. **ELIMINATION MODE** on that screen is how you
delete a save file.

Your progress saves automatically. Everything is written to `%LOCALAPPDATA%\ZALiA\`,
never to the game folder, so you can move or replace the game without losing a file.

---

## Controls

Keyboard and gamepad are both supported. Everything below can be rebound under
**OPTIONS → EDIT CONTROLS** (press **O** for options), and gamepads get a calibration wizard.

| Action | Keyboard | Gamepad |
|---|---|---|
| Move / climb / enter | W A S D or arrows | D-pad or stick |
| Attack | Ctrl | X |
| Jump | Space | A |
| Cast selected spell | T | Select / Back |
| Next / previous spell | Q / E | RB / LB |
| Pause / inventory | Enter | Start |
| Tracker window | Insert | |

**Down + Attack** while airborne is the **downward stab**. **Up + Attack** is the
**upward stab**. Both are techniques you learn, not items you find — and both are
essential. Many enemies cannot be beaten cleanly without them.

---

## The Screen

**Overworld.** You travel Hyrule from above. Stepping into tall grass, swamp, or
sand may drop you into a side-view encounter. Roads are safe.

**Side view.** Towns, caves, palaces and encounters. This is where you fight.

**MAGIC** and **LIFE** meters sit side by side in the bar along the top. To their
right are your levels, **ATTACK**, **MAGIC**, **LIFE**, with your experience under them. Collect enough experience and you choose which to
raise. Choose carefully — the cost of the next level rises with every point spent.

---

## Life, Magic, and Death

**LIFE** is your health. Lose it all and you lose a life.

**MAGIC** is spent casting. Blue jars refill it; red jars refill more.

**Heart containers** raise your maximum life. **Magic containers** raise your
maximum magic. There are many of each hidden across both continents.

Lose all your lives and you return to the North Castle — but keep your levels,
your items, and your spells. Death costs you position, not progress.

---

## Spells

Each town holds a wise man who will teach you a spell, usually after you do
something for the town first.

| Spell | What it does |
|---|---|
| **PROTECT** | halves damage taken — but see below |
| **JUMP** | leap far higher |
| **HEAL** | spend magic to restore life |
| **CUCCO** | become a cucco — small, light, and able to reach places Link cannot |
| **FIRE** | your sword throws flame |
| **REFLECT** | your shield turns back magic, and breaks certain barriers |
| **SPELL** | reveals what is hidden |
| **THUNDER** | strikes every enemy on screen |

Pick a spell with **Q / E** (**LB / RB**), cast it with **T** (**Select**).

### PROTECT and the RING stack

The **RING** reduces damage on its own, and PROTECT stacks on top of it:

| What you have | Damage taken |
|---|---|
| neither | full |
| **PROTECT** cast, no ring | half |
| the **RING**, no PROTECT | half |
| **PROTECT** *and* the **RING** | **a third** |

So the ring is worth having even before you learn PROTECT, and casting PROTECT is
still worth the magic once you have it. Any hit always does at least 1 damage —
nothing reduces it to nothing.

### About the CUCCO spell

If you know *Zelda II*, you are looking for the **Fairy** spell and will not find
it. HoverBat replaced it: where the original turned Link into a fairy, ZALiA turns
him into a **cucco**. It fills the same role — reaching places Link cannot — and
it is one spell, not two.

**There is a second, hidden tier to it.** A stronger form of the cucco exists and
it is not handed to you. If you are the sort of player who reads the manual
looking for something to chase, that is the thing to chase.

---

## Items

Some open the way forward. Some make you stronger. A few are simply worth finding.

### Things that open the way

| | |
|---|---|
| **CANDLE** | lights dark caves |
| **GLOVE** | break blocks with the sword |
| **RAFT** | cross water to the far continent |
| **BOOTS** | walk on water |
| **FLUTE** | wakes what sleeps |
| **CROSS** | reveals what you cannot otherwise see |
| **HAMMER** | clears boulders and trees from the overworld |
| **BRACELET** | for the deepest doors |
| **ALLKEY** | opens any palace lock, and is never spent |

### Things that make you stronger

| | |
|---|---|
| **SWORD** | a better blade |
| **SHIELD** | reduces damage |
| **RING** | halves damage, and stacks with PROTECT — see the note under Spells |
| **PENDANT** | |
| **MASK** | |
| **BOOK** | |

### Quest items

**NOTE** · **MIRROR** · **TROPHY** · **FLOWER** · **CHILD** · **MEAT** ·
**BOTTLE** · **MAP 1** · **MAP 2**

Townsfolk want these. Giving the right one to the right person is usually what
unlocks a spell, and under the randomizer they can be anywhere.

### Keys and crystals

**Keys** open palace doors and are **spent** when used — the **ALLKEY** is not.

**Crystals** go into the statue at the end of each palace. Six crystals open the
Great Palace.

### Pickups

**HEART** and **JAR** restore life and magic · **1UP** an extra life ·
**P-BAG** experience · a **FAIRY** restores you fully

---

## Palaces

Each palace ends with a boss and a crystal statue. Between you and it: locked
doors, moving platforms, and the elevator shafts that connect the floors.

Some palaces contain **falling passages** — step into one and Link drops through
to another part of the palace. A few of them are one-way. Look before you leap,
and remember that not every fall is survivable.

The **Great Palace** in the Valley of Death opens only when all six crystals are
set. It is longer and harder than anything before it.

Palace bosses do not go quietly.

---

## Some of what you will meet

Hyrule is not empty, and very little in it is friendly.

---

## Towns

Every town has people worth talking to. Some heal you. Some refill your magic.
Some teach a spell — usually only after you have done something for them.

Listen to everyone. In this game the townsfolk are not decoration: they tell you
where things are, and under the randomizer they are the only ones who know.

Beneath several towns are **basements** connecting distant parts of the map. Find
them and the journey gets much shorter.

---

## Randomizer

Turn it on at the file-creation screen and the world is rebuilt for that save.

You can randomize **items**, **spells**, **town locations**, **palace layouts**,
**enemy spawns**, **overworld biomes**, and more. Each save keeps its own settings,
so two files can be completely different quests.

**Start-with spells** let you begin holding spells you would normally earn. These
are per-seed choices — they do not carry between files.

**Hints.** Two separate systems will help you:

- **Boulder hints** — in every mode. Push the boulders in the circle in the right
  order and something opens. The towns tell you the order.
- **Item hints** — randomizer only. Villagers tell you where specific items went,
  in their own words. Turn these off at file creation if you would rather find
  everything yourself.

Signs keep their **original** town names even when town locations are shuffled, so
you always know which place you are standing in.

---

## Companion Pages

The game runs a small server on `127.0.0.1:8777` and serves three pages of its own.
It is **loopback only** — not reachable from your network, and nothing leaves your
machine. Open them from **OPTIONS → TWITCH OPTIONS → COMPANION PAGES**.

**Tracker** — every item, spell, container, key and crystal you hold, plus your
hints, live. Five themes. Built to be read at a glance across a room, so it works
as an OBS Browser Source at about 460 px wide. Add `?obs=1` to drop the background.
For a stream layout, `/tracker?strips=1` (or `?strips=2`) draws see-through strips;
use a 1920 x 1080 Browser Source.

**Jukebox** — every track in the game, playable on demand. Play in order, shuffle,
or repeat one. There are **five playlists**; press **DELETE** in game to cycle
through them. With the jukebox off, **PAGE DOWN** and **PAGE UP** switch to another
song that belongs to the area you are in.

### Playing your own music

Playlist five is yours. Drop music files into:

```
%LOCALAPPDATA%\ZALiA\music\
```

Create the `music` folder if it is not there. Anything you put in shows up in the
jukebox, listed by filename, with no importing or patching of any kind — the game
reads them straight off the disk each time the playlist is built.

**They must be `.ogg` files.** MP3 is deliberately not scanned: GameMaker's
support for it varies by machine, so an mp3 would sometimes play and sometimes
silently do nothing, which looks like a broken jukebox rather than an unsupported
file. Any converter will turn an mp3 into an ogg.

The track name shown is just the filename, so name them how you want them to read.

Your music obeys the in-game music volume like everything else, and switching
playlists or restarting picks up whatever is in the folder at the time — add and
remove files whenever you like.

**Twitch** — connect your channel and let chat into your run.

---

## Twitch Chat

Connect your channel on the Twitch setup page and your viewers can reach into the
game. Each command has a cooldown and a duration you control, so chat can be a
light garnish or a constant problem — your call.

Your token is stored locally and is never shown or sent anywhere else.

### Why you'd turn it on

Because a run stops being a solo performance. Chat can bail you out of a bad fight
or push you into one, and either way they are *in* the run rather than watching it.
Viewers who type something and see it happen four frames later stay.

### What chat can do

**Help you**

`!heal` restore life · `!mp` restore magic · `!fairy` both · `!1up` an extra life ·
`!invuln` brief invulnerability · `!protect` `!shield` `!reflect` grant a spell
effect · `!freeze` freeze every non-boss enemy on screen · `!smite` kill every
non-boss enemy on screen

**Hurt you**

`!hurt` damage · `!drain` drain magic · `!steal` takes one of your items and gives
it back later · `!curse` a slow non-lethal HP drain · `!slow` slow you to a walk ·
`!spawn <enemy> <n>` drop a named enemy next to you · `!swarm` a pack of random
enemies around you

**Mess with your head**

`!confuse` swaps left and right · `!flip` mirrors the screen · `!dark` kills the
lights · `!disco` colour-cycling overlay · `!party` disco and flip together ·
`!cucco` `!arise` turn Link into a chicken · `!shrink` `!grow` resize Link ·
`!speed` make him too fast to control ·
`!flame` `!heckler` spawns a jumping flame tagged with the viewer's name ·
`!music` reshuffle the soundtrack mid-run · `!np` what is playing · `!stasis`
freeze Link in place · `!disorient` confuse, plus up and down · `!tax` `!dmgup`
`!attrition` `!challenge` `!meth` and more — [COMMANDS.md](COMMANDS.md) lists every command.

### VS CHAT mode

Turn this on and it stops being a favour economy. **Chat's goal is to kill you.**

Healing, magic, extra lives, shields, invulnerability and presents are blocked, and
anyone who tries is told so. `!freeze`, `!smite` and `!speed` still work.

The game keeps score. Every death is a point **to chat**, shown on the stream
tracker as their running total. It does not reset when you do.

It is deliberately a *block* list rather than an allow list, so any hostile
command added later works in VS mode the day it ships.

### What the game remembers

![Graveyard](docs/graveyard.png) ![Nemesis and room grave](docs/room-grave-nemesis.png)

- **Graveyard:** the game over screen raises one cross per death, and a statue per hundred.
- **Room graves:** a cross stands where Link died, with the count, for the whole save file.
- **Nemesis:** an enemy type that kills Link 3 times gets a name, more health and harder hits. Beat it for bonus XP.
- **Chat mood:** a face in the bottom left. Nice chat sometimes drops magic or a fairy; mean chat sends an enemy.
- **Run card:** two panels after the ending, your numbers and then your chat's.

All five are on CHAT EXTRAS. **HELPERS ONLY** (TWITCH OPTIONS) lets chat only help.
`!say` (TTS, off by default) reads chat aloud.

---

## Options

![Death counter in the top bar](docs/death-counter.png)

**DISPLAY** — smooth, sharp, pixel-perfect, crisp-fill, CRT, or scanlines.
Fullscreen and window scale.

**SOUND / MUSIC / AUDIO SET** — separate sound and music volume, and several music sets
including a mix of NES arrangements. Set the audio set to RANDOM for a different
soundtrack each time.

**EDIT CONTROLS** — rebind everything. Calibrate a gamepad.

**PLAYER SKIN** — cosmetic only.

**RANDO OPTIONS** — randomizer settings: item marks, hints, enemy and graphics shuffles.

**TWITCH OPTIONS** — everything chat, plus the companion pages.

**OTHER** — HUD, quest timer, death counter and its skull reactions, room name, reset
all settings, and more.

---

## Two Players

**Experimental and unfinished.** A second player can join as a **fairy** that
carries Link's sword at full-health range and can reach what Link cannot. Plug in a
second controller and turn **CO-OP** on in OPTIONS; the switch resets to OFF every
time the game starts. It was built for a very young second player and is not being
developed further. For a full two-Link co-op, see
[z2rs](https://github.com/troyedwardsjr/z2rs), a separate project.

---

## Dev Mode

The development tools ship present but switched off, so nobody wanders into a
palette editor by accident.

To turn them on: enter **B B A A UP DOWN UP DOWN**, or put an empty file named
`dev_unlock.txt` in `%LOCALAPPDATA%\ZALiA\`. Delete it to switch them back off.

Unsupported, and quite capable of breaking your own save. It is there for
debugging.

---

## Getting help

Stuck, or found a bug? The [**Discord**](https://discord.gg/FSphHEsu8D) has a
channel for the port, and playtest builds go out there first.

---

## Credits

Original game by **HoverBat** — [ZALiA](https://github.com/ZA-LiA/ZALiA).
GameMaker 2026 port and additional features by **GAINEY**, with design and
playtesting by **LANEAGE**.

*Zelda II: The Adventure of Link* and related marks are trademarks of **Nintendo**.
This is a non-commercial fan project, not affiliated with or endorsed by Nintendo,
and is not sold.

---

**ZALiA 2.0** &middot; [Download](https://github.com/tacosarebesthot-jpg/ZALiA-release/releases/latest) &middot; [What this port adds](FEATURES.md) &middot; [Twitch setup](TWITCH_SETUP.md) &middot; [Discord](https://discord.gg/FSphHEsu8D) &middot; [Patreon](https://www.patreon.com/cw/gainey666) &middot; [Changelog](CHANGELOG.md)
