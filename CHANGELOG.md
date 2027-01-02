# ZALiA 2.0 changelog

Version shows bottom-right of the title screen and answers `!version` in chat. Playtest zips are named after it. Dates are the day the build went out.

## 2.1.19 — 2027-01-01

**New**

- New MUSIC ORDER option, set to FRESH by default: random music comes in a new order every time you start the game, and songs don't repeat until the rest of their group has played.

**Changed**

- **HALLOWEEN is now one row: AUTO / ON / OFF.** It starts on AUTO for everybody, so if you had it off, set OFF again. AUTO follows the date: small things Oct 24 to Nov 1, the big event Oct 31.
- **Esc on the title and file-select screens now asks first.** Press it again to quit.
- **A chat spawn version that does not exist now becomes the nearest one.**
- **VS CHAT and NO MERCY: chat can no longer heal you with !trickortreat or another spelling of a helping spell.**
- **The Mega Man Met no longer pops up out of nowhere.** It now takes the place of an Octorok already in the room. No Octorok, no Met.

**Fixed**

- **The game no longer crashes in rooms with a push block.** The same bug could also hit rooms with breakable blocks, moving platforms or smasher traps, and Ganon's room.
- **Some chat spawns no longer crash the game.**
- **Chat commands you switched OFF stay off** after a restart or a reconnect.
- **Quit menu NO takes you back** to the talk, pause or level-up screen you came from.
- **A controller that drops out no longer leaves buttons held,** and gets player 1 back when it returns.
- **A second controller no longer changes player 1's button layout.** It takes over if the first one is lost.
- **N and M keys: the second press brings the sound back.**
- **Christmas (until January 6): presents no longer come out the same over and over,** and Link's snowball flies level with his blade.
- **Title and file-select music no longer repeats a few seconds over and over.** Random picks there now skip very short clips.
- **Holding both bumpers and both triggers on a pad no longer freezes the game.** It was a developer pause.

## 2.1.18 — 2026-12-26

**Changed**

- **The room name in the top right corner is gone.** It was there for troubleshooting. To get it back: press O, then OTHER > ROOM NAME > SHOW.

Everything else is the same as 2.1.17.

## 2.1.17 — 2026-12-25

**New**

- **Skip the song in the room you're in.** With the jukebox off, Page Down and Page Up change to another song from the same area's own songs. If the area has only one, it says so. With the jukebox on, the keys work as before.
- **Navi flies across the screen**, past Link, while she talks (side-view screens). Follows the NAVI VOICE row.

**Changed**

- **Snow falls on every outside side-view screen**, not only in towns and on the map. Caves, palaces and houses stay dry. Follows XMAS MODE.
- **Graves in the rooms** lost their black outline and the black box behind the number.

**Fixed**

- The tracker, jukebox and setup pages could stop loading during a long stream until the game was restarted. Dead connections are now cleared after 15 seconds.

## 2.1.16 — 2026-12-25

**New**

- **Two panels after the ending.** First your numbers: time, deaths, enemies beaten, who killed you most. Then chat's: the five busiest chatters, the command each of them used most, and what the game thinks of that. At the bottom: the most spammed command, who killed Link most and who was nicest.

A or START moves on. If nobody typed a command, chat's panel stays away. RUN CARD on CHAT EXTRAS turns both off.

Chat is counted per save file from this version on. Everything else is the same as 2.1.15.

## 2.1.15 — 2026-12-25

**New**

- **Graves in the rooms.** A cross stands where Link died, with the number of deaths in that room. They stay for the whole save file.
- **Nemesis.** An enemy type that kills Link 3 times gets a name over its head, more health and harder hits. Beat it for bonus XP.
- **Chat mood.** A small face in the bottom left corner shows how chat is behaving. Be nice and it sometimes drops magic or a fairy. Be mean and it sends an enemy. With HELPERS ONLY on, no enemies come.
- **Run card.** After the ending: your time, deaths, who killed you most, and which chatters helped or hurt the most. Kills and chat numbers count from this version on.
- **About 400 new joke lines**, for deaths, bosses, chat commands, the title screen, the ending and Halloween.
- **9 new free Rocket League words:** `!mybad` `!sorry` `!omg` `!holycow` `!sick` `!needboost` `!igotit` `!taketheshot` `!thisisrl`.

**Changed**

- **Fewer popups.** Two on screen at most, the rest wait their turn, and the same command three times is one popup with X3.

All of it can be switched off on CHAT EXTRAS: ROOM GRAVES, NEMESIS, CHAT MOOD, RUN CARD, POPUPS AT ONCE.

**Fixed**

- Many popups were cut off at the end, and long names were split on KILLED BY.
- The 1UP reminder always said the same number of minutes.
- On Halloween, town jokes replaced the Halloween text.

## 2.1.14 — 2026-12-24

The title screen now shows the version **and the day it was built**, so you can tell which one you have.

**If Christmas is missing:** look at TWITCH OPTIONS > XMAS MODE. If you switched it off when the music was clicking (fixed on the 18th), it is still off. Turn it back on.

**New**

- **The graveyard.** The game over screen counts your deaths: one cross for each, rising out of the ground around Ganon, and a statue for every hundred. Ganon says the number in big gold digits and has about 90 new lines. Rows GRAVEYARD and GRAVES RISE on CHAT EXTRAS; off = the old screen.
- **New death counter in the top bar.** A small skull and the number. A Bubble stomps each new death in, and at 10, 50 and every 100 Ganon's skull laughs. Turn it on with OTHER > DEATH COUNTER; SKULL REACTS under it turns the animations off.
- **HELPERS ONLY** (TWITCH OPTIONS): chat can only help. Heals, lives, good spells, presents and music work; nasty commands are refused and cost nothing. Off by default.
- **INFINITE LIVES and XMAS MODE** are near the top of TWITCH OPTIONS now, and **XMAS MUSIC** has its own row on CHAT EXTRAS (off by default).
- **`!say <text>`**: the Windows voice reads chat out. Off by default (TTS rows on CHAT EXTRAS: who, volume, voice). Mods stop it with `!shutup`.
- **Tracker for stream layouts.** See-through strips for OBS: items and spells along the bottom, palaces down the right side. Browser source at 1920 x 1080: `http://127.0.0.1:8777/tracker?strips=1`. `?strips=2` is the same with a new icon set and small animations when you find something.
- **More than 200 new town lines.**

**Fixed**

- Presents no longer land inside walls or over pits.
- `!sleigh` on the overworld took its points and dropped nothing. Santa now owes that present and drops it on the next side-scroll screen.
- A Santa Moblin no longer turns into a Mega Man Met when XMAS MODE goes off.

## 2.1.13 — 2026-12-16

**Third refresh, 2026-12-19.** Zips replaced in place again, still V2.1.13. Fixes from the 12-18 stream:

- **`!music` no longer plays two songs at once.** Many jukebox tracks were started as a sound effect, so the room music kept going underneath. The jukebox now stops the room music first. Same fix for the in-game jukebox.
- **`!haunt` keeps its skulls.** They used to vanish when Link changed screen. For the 20 seconds of the haunt, every new battle screen gets them again.
- **Cameo mobs match the music.** Mega Man Mets could show up under Castlevania music (and the other way round) because the game went by the last track it announced. It now goes by the track that is playing.
- **`!beef` mobs stand on the floor.** Beefed-up enemies grew from their middle and sank into the ground. They grow up from their feet now.
- **Ignored yourself? Type `!unignore`.** A chatter who ignores themselves can lift it themselves. If someone else ignored them, only a mod can.
- **New: `!taunt`** (`!kahn`) plays a Shao Kahn line (KAHN HECKLES row), and **`!heylisten`** (`!listen`) makes Navi speak (NAVI VOICE row). 5 points each.
- **Navi speaks on her own** every 4 to 8 minutes while chat is connected (NAVI VOICE row turns it off).
- **More Shao Kahn at bosses:** he taunts on 1 in 2 hits instead of 1 in 4, up to 4 times a fight instead of 2.
- **Toasty less often:** a random Toasty now comes at most once every 20 minutes, so it is a surprise when it pops. `!toasty` still works any time.
- **New spellings:** `!big` (grow), `!araise` (arise), `!rooted` (root), `!blackout` (dark), `!treasurechest` / `!freeshit` / `!magicalsurprise` (present).

**Second refresh, 2026-12-18 (evening).** Zips replaced in place once more, still V2.1.13. If your Christmas music was clicking, grab it again:

- **Christmas music clicking fixed.** With XMAS MODE on, towns and the overworld played nothing but a clicking noise: the Christmas tracks were never registered as music, so the game restarted them every frame. They are registered now, and `!music` / the jukebox play them properly.
- **Towns and the overworld keep their normal music in December.** The Christmas tracks are still in the jukebox and on `!music`. `xmas_music=1` in `twitch_config.txt` puts them back in towns and on the overworld.
- **No more Moblins out of thin air.** A Santa Moblin used to walk into every side-view room on its own. Now one only ever comes out of a present (the 1 in 4 that is coal).
- **Santa shows up sooner.** The first sleigh pass comes 45 to 90 seconds in, then every 2.5 to 5 minutes as before.

**Refresh, 2026-12-18.** The zips were replaced in place again, still V2.1.13. If you downloaded before the 18th, grab it again for this:

- **Navi finally talks.** Her "Hey, listen!" was coded but the sound was never in the game, so she has been silent all along. On about 1 in 150 chat commands she now says "Hey, listen!", "Look!" or "Hello!", and "Watch out!" only when chat does something nasty to Link. On/off: **NAVI VOICE** under Twitch options > Chat extras (`navi_voice=`, on by default).

**Refresh, 2026-12-17.** The release zips were replaced in place (same version number) after an audit of what shipped the day before. If your title screen says V2.1.13 but you downloaded on the 16th, grab it again.

- **Link's sword beam is the snowball** in season. The 16th only swapped the enemy beam.
- **Toasty is its own thing.** `!toasty` pops the corner head alone, with no FLAWLESS line. The random Toasty rolls on a sword downthrust kill (Zelda II's uppercut) at the TOASTY row's odds, instead of riding a finisher.
- **Santa's sleigh redrawn** (Codex, from the live frame): readable Santa, curled runner, real antlers. Drawn crisp at the GUI scale, and it now starts and ends fully off screen.
- **Metal Christmas, open licence**: `!music metalxmas` plays one of six metal carols by DavidKBD (CC BY 4.0) or "Metal Christmas Hellish Sleighs" by JustMEr0 (CC BY 4.0); `!music evilsanta` plays the Anti-Claus theme. They live in the jukebox only, never in the room pools.
- **Audit fixes**: a sleigh gift obeys NO MERCY and VS CHAT like `!present` does; a wrapped box can't hurt Link or be picked up before it opens; no coal Moblin in towns or boss rooms; a sleigh in flight ends when the season or the row goes off; a `!sleigh` only counts as delivered when a box really dropped (it retries across the pass); session cleanup ends the sleigh and removes boxes and cameo guests; the Santa hat comes off a guest that outlives the season; reset-to-defaults covers `xmas_force` and `present_coal_1in`.

Christmas, Mortal Kombat and a round of chat fixes from five code audits. Every new thing has an on/off row under **Twitch options > Chat extras**, and every row is listed in [TWITCH_SETUP.md](TWITCH_SETUP.md).

**Christmas mode** (XMAS MODE row, on; runs December 1 to January 6 by the PC clock)

- **Snow** on the overworld, in towns, on the title and on the game over screen. **Santa hats** on Toasty, the title logo and (a black one, like his shadow) on game over Ganon. **MERRY CHRISTMAS** on the title.
- **Snowball sword beams.** Every beam is a snowball for the season.
- **Santa Moblins**: a Moblin in a Santa hat. *(Changed 12-18: they only come out of presents now, see the second refresh above.)*
- **Christmas music** in towns and on the overworld: Home Alone 1 and 2 (NES), Home Alone 2 (SNES) and Daze Before Christmas (SNES). Seven more of those tracks are in the jukebox. Out of season the normal music comes back on its own. *(Changed 12-18: off by default now, the tracks are on `!music` and in the jukebox; `xmas_music=1` turns it back on.)*
- **Santa's sleigh** flies across the sky every few minutes on the title, the overworld and the cutscenes. Some passes drop a present on Link.
- **`!present`** (`!gift`, `!presents`; 10 points): a wrapped box drops in front of Link and opens into a P-bag, a magic jar, a fairy or an extra life. 1 in 4 is coal, and coal is a Santa Moblin. `!present coal` asks for the Moblin. A wrapped Moblin stays still until the box opens.
- **`!sleigh`** (`!santa`, `!hohoho`; 10 points, 60 s cooldown): Santa flies over now and drops one present on Link.
- Config only: `xmas_force=1` turns the season on any day (0 off), `santa_sleigh=0` parks the sleigh, `present_coal_1in=N` sets the coal odds.

**Mortal Kombat** (from Lane's 12-06 stream)

- **21 arcade stage tracks** from MK1, MK2 and MK3 in the boss music pool and the jukebox.
- **LINK VS BOSS banner** when a boss shows up (VS SCREEN row).
- **Shao Kahn heckles** Link when he gets hit or dies at a boss (KAHN HECKLES row). Rare on purpose. "I am Shao Kahn" and "feel the wrath" are out of the pool at Lane's request.
- **Death jokes** (DEATH JOKES row): the death and game over screens sometimes say something other than RETURN OF GANON.
- **Cameo mobs** (CAMEO MOBS row): guest enemies that match the music. Medusa Heads on Castlevania tracks, Mets on Mega Man tracks (`cameo_met=0` parks the Met). Both ripped from the original cartridges. Cameos stay out of towns and boss fights, face the way they travel, and the Met shoots toward Link.
- **Mega Man boss themes** in the boss pool: MM1 Boss and Wily Boss, MM2 Boss, MM3 Wily Castle Boss (MM4 and MM6 were already there).

**Fixed**

- **`!toasty` never showed Toasty** since 2.1.12: the splash fired but the Toasty pop was skipped. Found by the audit, fixed, and a selftest row now watches it.
- **`!song`** (`!np`, `!nowplaying`, `!track`, `!z2song`) and **`!cuco`** were documented and priced but did nothing.
- **`!poison` could never kill**: at 0 HP Link kept walking. It kills in side-scroll rooms now.
- **NO MERCY and VS CHAT** gates missed `!spell life`, `!spell shield` and the other helpful spells cast through `!spell`.
- **Stacked `!speed`** ended when the first one ran out. The multiplier now holds while any speed request is live.
- **Shrink, grow and beef colours** smeared into off-palette shades: the scaled draw sampled the sprite bilinearly. It samples nearest now, so a 1.5x or 0.6x Link and a beefed mob keep flat NES colours and crisp edges.
- **Trick-or-treat** tails took more than two hearts on a big life bar.
- **Session cleanup** on a file load, the title screen or the panic key now also cancels a running `!vote`, drops queued splash lines and clears a pending `!boulder`.
- Christmas music no longer lingers after January 6 on a room that was still playing it.

**Docs**

- [TWITCH_COMMANDS.txt](TWITCH_SETUP.md) in the game folder: 30 lines rewritten for a first-time viewer, every cost and duration checked against the code. [COMMANDS.md](COMMANDS.md) has `!present`, `!sleigh`, `!cuco` and `!z2song`.

## 2.1.12 — 2026-11-22

Lane's 2026-11-20 stream (his first on 2.1.11; seed completed) plus two long-standing port bugs found the same week.

**Fixed (port bugs)**

- **Bats never spawned.** In every 2.x build, every bat the room data places (caves, palaces, the Tantari Desert cave Lane kept asking about) was silently dropped when the screen loaded: the bat is the first object in the GameMaker project, so its object index is 0 and the loader read "0" as "no object". Lane's "no bats all seed" from 11-06 was this, not the randomizer.
- **Title screen.** The ZELDA II logo and the story crawl never played in any 2.x build (GitHub issue #2): the silent track that clocks the title scroll restarted its 8 second intro forever instead of handing off to the 60 second loop. Logo at about 9 s, crawl from about 35 s, then it repeats.
- **`!music` never ended** and changed songs every screen. The jukebox's own auto-advance kept the chat request alive. A request is now one song: it resumes across a screen change and the room music comes back when it ends.
- **`!adhd` could be cancelled** by crouching or riding an elevator. Up and Down do nothing while it runs.
- **`!qe` ignored its seconds.** `!quantumentangle 60` now lasts 60 s (3 s without a number, cap 60).

**New for chat**

- **`!toasty`**: the FLAWLESS splash with the Toasty pop guaranteed. 30 points. Refused if the TOASTY row is off.
- **z2 prefix**: every verb also works as `!z2<verb>` (`!z2bet`, `!z2points`, `!z2top`) for channels where StreamElements answers the plain name first.
- **`!ambush` drops a 3-boulder wall too** (Lane: "just combine the two"). 35 points.
- **`!beef` hits bosses** as well: double HP, double damage, drawn 1.5x.
- **Chat-cast spells last the whole screen** like a real cast (`!jump`, `!shield`, `!reflect`, `!spell <name>`). Fairy keeps the effect length.

**Ending**

- After the **first quest** a Mario-style card: "Thank you Link! But our princess is in another castle... the second quest awaits." (Lane and Gainey, 11-20.)

**Docs**

- [COMMANDS.md](COMMANDS.md): the viewer-facing command list, checked against the game before every release.

## 2.1.11 — 2026-11-09

Lane's 2026-11-06 stream and his Discord answers (2026-11-09). Chat finally has ways to bother Link on the overworld.

**New for chat**

- **`!prison`** (`!jail`, `!lockdown`; Lane's idea, his rules): the room's exits lock and chat sends 3 waves of 3 random enemies, harder each wave (the last wave is every enemy's strongest version and plays the fast music). Clear all three to walk free. Not in boss rooms, not on the overworld. Dying ends it, and so does falling down a pit (the one exit that stays open). A wave that can't be finished (an enemy flew off) moves on after 60 seconds. One prison per 10 minutes for the whole chat. 50 points.
- **`!flute`** (`!warp`, `!tp`): warps Link to a random town he has already been in, the other continent included once he has been there, with the game's own flute-warp (the tune, the spin, the landing). Works without the flute. Typed off the overworld, it waits until Link is back on the map. One per 10 minutes for the whole chat, its own clock. 40 points.
- **`!boulder [1-5]`** (`!rocks`, `!roadblock`): a wall of boulders right in front of Link on the overworld (default 3). The hammer breaks them like any boulder; they all go away when Link leaves the overworld. Never on an entrance. Without the hammer, the wall only drops if Link can still walk out. 20 points.
- **`!ambush [1-6] [secs]`** (`!hunt`, `!blobs`; Gainey's ask): big encounter blobs appear around Link on the overworld and hunt him (default 3 for 20 s, up to 60 s). Touching one starts the fight like a normal encounter. `weak` for the small ones. 25 points.

**Streamer switches (CHAT EXTRAS)**

- **NO MERCY** (on by default): with it off, `!challenge` is refused, and turning it off ends a running one. Lane, 11-06: with INFINITE LIVES on, a challenge never ends on its own. `challenge=1/0`.
- **FAST MUSIC** (on by default): the music speeds up while `!speed` or `!meth` runs, Super Mario Bros under-100-seconds style. `fast_music=1/0`.
- **TOASTY** is now "1 in N": OFF or 1 in 2 to 1 in 50 (default 1 in 10), instead of a percent on every flawless. `toasty_1in=` (an old `toasty=0` still turns it off).

**Fixes**

- The Toasty head had the top of the hair cut off. Re-cut from the arcade sheet, 8 pixels taller.

## 2.1.10 — 2026-10-29

Everything Lane's first 2.1.9 stream (2026-10-24) turned up.

- **FINISH HIM** fired right after FIGHT! at every boss entry (the boss bar reads empty until the boss's own update fills it). Now it only speaks when a boss you have not been hit by is down to its last bar, per Gainey's call.
- **Babality** played its jingle over FLAWLESS VICTORY. It now waits its turn like the other finishers.
- **Dying during the crystal cutscene lost the level-up.** The crystal counted, the XP never came, and chat's `!swarm` mobs could still hit Link while he stood there. Link cannot be hurt from the moment the crystal is accepted until the refill ends.
- **`!help` / `!commands` card** covered the whole screen for 8 seconds. New CHAT EXTRAS row **HELP CARD**, off by default: off, chat gets a one-line toast pointing at the pinned list; `!help <verb>` still answers.
- **`!steal` landed on paper only** for the boots: the overworld converts the boots water tiles once when it loads, so clearing the item changed nothing. Stolen boots now put the water back (and the restore puts the path back). `!steal boots` / `!steal candle` steal the named item when Link holds it instead of a random one.
- **Chat `!spell` moved your spell cursor.** It no longer does.
- **COMMAND PRICES** row (CHAT EXTRAS, on by default): off, every command is free while chat still earns points for `!bet` and `!bounty`. The POINTS ECONOMY text no longer claims commands must cost points.
- **COMMAND SOUND is now off by default** (Lane turned it off in the first 15 minutes). The row is still there.
- **INFINITE LIVES** row (CHAT EXTRAS, off by default). Lane, 10-28: "an infinite life mode that I can toggle, so that people don't feel so bad killing Link all the time and making me game over." Link still dies and restarts the area, but the life count never drops, so no game over and no XP penalty. `inf_lives=1` in `twitch_config.txt`.
- `!music mario2` / `smb2` / `mm2` find the Super Mario Bros 2 and Mega Man 2 tracks.
- **`!beef`** (Lane, 10-24 on air and 10-28 in Discord: "double hp and bigger sprites, let's do it"): every non-boss enemy on screen, and any that shows up while it runs, gets double HP, hits for double, and is drawn half again as big. 40 points. The HP halves back when it ends.
- **Two port crashes found by the test matrix:** a mob killed past the edge of the room (easy with `!flashbang` or `!smite` after it wandered off-screen) read the tile grid out of bounds, once when it died and once when its drop landed. GameMaker 1.4 returned 0 there; the new runtime throws. Both reads are bounds-checked now.
- **`!song` is gone.** It collided with the Streamlabs song-request `!song` on Lane's channel (Streamlabs answered every time). `!np`, `!nowplaying` and `!track` still show the current track.
- **`!music <name>` plays the whole track.** Two things cut it short before: the request only ran for the EFFECT LENGTH setting (5 to 60 s), and walking onto a screen with a different theme (or an item jingle) stopped all music with nothing restarting it, so the song died and silence followed. Now the request lasts the track's length, pauses for the room change or jingle, and picks up where it left off.
- **`!ghost` fades every enemy.** Enemies with their own draw code (Daira, Bot, Eyenocc, Fokka and others) stayed solid, worst when they attacked. Bosses are still exempt.
- **`!vote smite or 1up`** works: "or", "vs" and "/" between the two options are ignored instead of counting as a third.
- **No more accidental palette editor.** The trigger+bumper+Y pad chords that opened it on the playtest build are gone. CTRL+P and OPTIONS > DEV TOOLS > COLOR still open it.
- Navi's "hey listen" went from 1 in 10,000 commands to 1 in 150. It is still silent until a clip named `snd_navi_heylisten` is added to the project.

**106 more NES tracks** (Gainey: "we're getting bored with the tunes, keep what we got, add more from NES, good game music only"). Rendered from the NSF rips at their tagged loop lengths and wired into the zone pools, so they play in the game as well as in `!music`: Ninja Gaiden, Shadow of the Ninja, Power Blade, Vice: Project Doom, Kabuki Quantum Fighter, Batman: Return of the Joker, Castlevania 1 and 3, Blaster Master, Metroid, Journey to Silius, Mega Man 4 to 6, Gargoyle's Quest II, Battletoads, Rygar, Astyanax, Zanac, Gradius, Life Force. By zone: 64 stage/dungeon, 20 boss, 11 title, 6 overworld/town, 5 tunnel. Nothing was removed.

**Halloween week (Oct 24 to Nov 1, automatic; `halloween=1/0` in `twitch_config.txt` forces it on or off)**

- The title screen says HAPPY HALLOWEEN and plays Vampire Killer. Link wears the purple Shadow Link palette for the week (the ring and PROTECT tints are hidden; the HUD still shows both). Rooms that have a dark palette never reach full brightness, candle or not.
- **`!trickortreat`** (20 points): heads, full hearts and magic; tails, two hearts gone and three Bubble skulls. One knock per chatter per 5 minutes. Outside the week it answers "come back then".
- **`!haunt`**: 20 s of `!dark` + `!ghost`, three skulls, and the Castlevania boss track. Works all year, free during the week.
- A bare `!music` or `!music random` shuffles only the Castlevania tracks during the week. `!music spooky` does that any day.

**New for chat (the 10-24 `!suggest` round, approved by Gainey)**

- **`!spawn` knows the whole roster** (Gainey: "we need to expand the mob spawn list, lots missing, aka color variants"): 40 enemies by name, colour/strength versions (`!spawn blue goriya 2`, `v2`), and `!spawn random`. `!help mobs` lists them.
- **`!slimed <rank> <secs>`** (asm0deus): slime rain. Bots fall from the top of the screen for the duration, rank 1-3 sets the pace. Lane on air: "like a speedrun with tower defense in it ... good idea." Respects the SWARM CAP.
- **`!rust`** (asm0deus): the sword hits two levels lower for the effect length. Nothing else changes, so no level-up can misfire.
- **`!adhd <secs>`** (asm0deus): Link keeps walking the last direction he walked whenever you let go of the stick.

## 2.1.9 — 2026-10-19

Built from the 2026-10-09 stream, then trimmed to what Lane confirmed on 2026-10-14.

- **COMMAND SOUND**: a short blip each time a chat command lands, at most one every two seconds. **If a busy chat makes it annoying, turn it OFF: OPTIONS → TWITCH OPTIONS → COMMAND SOUND**, or `cmd_sound=0` in `twitch_config.txt`. `cmd_sound_name=` picks a different sound.
- **First-use hint** (off by default, Lane passed on it): `first_use_hint=1` toasts each verb's `!help` line the first time it lands in a session.
- **`!1up` reminder** (off by default, Lane passed on it): `oneup_nudge=5` toasts a `!1up` reminder after that many minutes on your last life. Silent in VS CHAT and `!challenge`.
- **CHAT EXTRAS page** (OPTIONS > TWITCH OPTIONS > CHAT EXTRAS): every switch below that used to be a `twitch_config.txt`-only key is now a menu row: first-use hint, 1up reminder, swarm cap, Toasty chance, MK2 announcer, Babality chance, chat bets, bounties. The file keys still work; the menu writes them.
- **Swarm cap**: with mods skipping cooldowns, five `!swarm`s landed inside a minute. `!swarm` is now refused (no charge) once 14 enemies are on screen, and trimmed to fit below that. `swarm_cap=` changes the number.
- **Toasty**: after a flawless finisher, Dan Forden's head slides in bottom-right with the yell, timed like the MK2 cabinet. `toasty=` is the percent chance (50, Lane's call; 100 = every flawless). Off with the rest of the MK2 splash (MK2 SPLASH row).
- **MK2 announcer pack**: FIGHT! when a boss has been up for a second, FINISH HIM when its bar hits a quarter, EXCELLENT when a chat `!swarm` is wiped out in one room without Link taking a hit. `announcer=0` turns the voice off; the MK2 SPLASH row off silences it too.
- **Babality**: a flawless boss kill while Link is `!shrink`-ed (or 15% of the time otherwise, `babality=`) ends with the Babality jingle and a baby-sized Link for three seconds instead of a fatality.
- **`!bet win 20`**: while a boss is on screen, stake points on `win` (2x), `flawless` (5x, also pays the win bettors) or `death` (3x). One bet per chatter per boss, 5 to 200 points, paid when the fight ends; a boss Link walks away from refunds everyone. Needs the points economy on. `bets=0` turns it off.
- **`!bounty moblin 30`**: points on the next Link kill of an enemy type (the `!spawn` names), pays 2x to whoever posted it. **Off by default**: `bounty=1` in `twitch_config.txt`.

## 2.1.8 — 2026-10-05

Rolls up 2.1.6 and 2.1.7, which only ever went out as source. The biggest round since 2.1.0: the Twitch side got a code review and a test harness that drives every chat verb through the real chat entry and grades the result, and everything the review turned up is fixed.

**New for chat**

- `!help <page>`: `!help hurt`, `chaos`, `mobs`, `fun`, `rl` or `mods` shows one page with what every verb on it does. Bare `!help` still shows the whole card and now ends with the page list.
- `!vote <x> <y> [secs]`: chat picks between two effects. Type `x` or `y` (or `1` / `2`) to vote; one ballot per chatter, last one counts; the winner fires when the clock runs out, a tie fires both. Starting a vote, voting and the winner are all free.
- `!catslap [n]`: three slaps from alternating sides, no damage. `!flashbang`: one white flash plus the smite hit on every non-boss enemy on screen. Both also run from the drop-file route, so a Tangia channel-point redeem can drive them through Streamer.bot.
- Death blame: the death plate names the verb and the chatter (KILLED BY name / !SWARM, KILLS: 3) and `!kills` shows the top three. `!top` shows the richest chatters when the points economy is on.
- `!undeny [what]` (or `!deny <what> off`) lifts a lock early. No FLAWLESS splash on a boss that killed you.
- `!ignore <name>` / `!unignore <name>`, mods and the broadcaster only: a muted chatter is dropped before commands, votes, points or joke pools see them. Survives a restart.
- `!kill` is gone (too strong, never used live). `!poison` stays.

**Cooldowns, mods, points**

- A per-chatter cooldown (30 seconds by default, CHATTER COOLDOWN row, `user_cooldown=`) on top of the shared one, with its own WAIT toast.
- Mods and the broadcaster skip both cooldowns (MODS SKIP COOLDOWN row, `mod_bypass=`), and a bypassed command does not arm the shared timer for everyone else.
- The points economy is **on by default** now; chat kept asking whether it was. An existing `points=0` in `twitch_config.txt` is still honoured.
- A refused command costs nothing and earns no kill credit. A `!swarm` queued off a battle screen is charged when queued and refunded if a death empties the queue. The game-over GG / EZ callout gets its credit back.

**On screen**

- EFFECT TIMERS: a top-right strip of the running effects with seconds left, plus the live vote tally. Row on the TWITCH OPTIONS page, `effects_hud=`.
- The MK2 FLAWLESS / FATALITY / FRIENDSHIP splash is arcade-sized and draws over the toasts and the help card; FRIENDSHIP's letters are no longer chopped at the bottom.
- `!heckler` / `!flame` show the chatter's name over the flame.
- A gamepad unplugged mid-run shows CONTROLLER LOST. An unreadable save slot says SAVE N UNREADABLE and points at the checkpoints folder. These system notices always show, whatever the toast settings.
- Death plate: KILL #1 lost its # (not in the font); it reads KILLS: 1 now. Four notice lines longer than the plate were being cut off.

**Options**

- OTHER → DEATH COUNTER is a saved player toggle (it was dev-only and never saved).
- OTHER → RESET ALL SETTINGS (press twice): audio, HUD, the OTHER page and the TWITCH OPTIONS page go back to defaults. Controls, the DISPLAY page, the audio set, randomizer options and the Twitch login are kept.
- The OTHER page scrolls; BACK no longer prints over the description text.
- Escape opens the quit menu in fullscreen too (it used to leave fullscreen first). Alt+Enter only toggles fullscreen.
- TWITCH OPTIONS: CHATTER COOLDOWN, MODS SKIP COOLDOWN and EFFECT TIMERS rows.
- ELIMINATION MODE on the file select wants START twice on a slot that holds a save; the armed slot flashes ERASE? START, and moving the cursor disarms.

**Fixed**

- Timed chat effects used to survive a death or a file load (the ice floor, the chicken). They end now. `!challenge` is the one that rides through a death; it ends on a game over or when you leave the palace.
- `!arise` gave a tier-2 player the tier-1 chicken.
- `!grow` / `!shrink` keep Link's feet on the floor. `!flip` / `!party` no longer crop the view in scrolled rooms.
- A chat chicken that wore off left Link 8 px inside the floor.
- `!invuln` lasted 105 seconds. `!deny jump 10` ignored the 10.
- Cucco form obeys `!speed` / `!slow` (2.1.6). `!steal` only takes items that are live-gated, so a steal is never invisible (2.1.6).
- A near-miss typo (`!stasus`, `!refil`) gets a did-you-mean toast; `!music` with no match and `!spell` with an unknown name say why (2.1.7).
- `!hurt` is capped at 1 to 8 quarter boxes and stops at 1 HP (it was lethal via `!hurt 999`). `!drain` is capped at four bars.
- Chat link: a dead connection is noticed and reconnected (this runtime never reports the far end closing); a bad token stops the reconnect loop instead of retrying forever; chat lines split across packets are reassembled (a split `!spawn moblin 6` used to run as `!spawn mob`); connecting no longer stalls a frame on a dead route; the game's own web server no longer answers the Twitch socket.
- Saves: every good save decoded to an empty map on this runtime; save slots, checkpoints, prefs and `twitch_config.txt` are written to a `.tmp` and swapped in, and a leftover `.tmp` is recovered; a save that could not be written (another program holding the file) says SAVE N NOT WRITTEN instead of claiming success; a corrupt prefs file no longer crashes every boot.
- `!steal` never bakes into a save or a checkpoint.
- Playtest builds no longer fire the bare debug hotkeys (a stray L, 2 or X).
- The tracker file is written at most twice a second during play (was 15 times).
- `tls=1` in `twitch_config.txt` connects over wss on port 443 so the token never crosses the wire in the clear. Opt-in.

## 2.1.5 — 2026-09-16

From the owner's own playtest stream:

- Toasts moved to the top-left, out of the way of the run timer and gameplay.
- Toasts no longer announce sound-effect and jingle names, only the music track playing.
- Removed the always-green pixel bottom-left (the old Twitch live dot).
- `!party` / `!flip` no longer break the viewport in wide rooms.
- Dropped a 2.5-second Wily boss loop from the random boss pool.
- ZELDA 1 JINGLE plays the real Zelda 1 item fanfare.

## 2.1.4 — 2026-09-15 (hotfix)

- **TWITCH page is back in the options menu.** Since 2.1.0 the in-game TWITCH page (CHAT JOKES, CHECKPOINTS, POINTS ECONOMY, ROCKET LEAGUE, cooldown, effect length) had no way in. Press O, pick **TWITCH OPTIONS**. The browser hub (jukebox, tracker, Twitch setup) is the COMPANION PAGES row on that page.
- **Downloads for 2.1.1, 2.1.2 and 2.1.3 ran old game code.** A packaging mistake shipped the 2026-09-10 game data next to the new music, so chat jokes, Rocket League quick-chat, the points economy, checkpoints and the reshuffler were missing from those zips. 2.1.4 ships the real build; the packager now refuses to zip a build that does not carry its own version number.
- **Version number** shows bottom-right of the title screen again.
- **Run timer** (top left) sits in the black HUD bar instead of hanging over gameplay.
- **LEVEL UP!** toast only pops on an actual level up, not every time the game starts.
- **Player options** on the TWITCH OPTIONS page, all saved: MUSIC TOASTS, CHAT TOASTS and GAME TOASTS (each OFF or 1 to 30 seconds on screen, your pick), MK2 SPLASH, ZELDA 1 JINGLE and BIG TIMER on/off. Music and game toasts are **off by default** (chat toasts stay on, 4 seconds); the MK2 lines and the easter eggs always show. The Twitch status dot only shows while Twitch is on, and the timer is a bit smaller.

## 2.1.3 — 2026-09-12

- **Rocket League quick-chat.** ROCKET LEAGUE toggle on the TWITCH page (on by default). The game throws quick-chat plates on its own: WHAT A SAVE! when you survive at one heart, WHOOPS / SORRY / NOOOO on a death and GG or EZ on the game over screen when chat did it, CALCULATED. on a boss kill that cost you health, WHIFF after five swings that hit nothing, NICE BLOCK! on a shield deflect, BUMPING! on knockback, NICE DEMO! on a crush, NEED BOOST! at empty magic, ALL YOURS. on the fairy spell, ROTATE! when you walk straight back into the room you just left. Chat gets `!niceshot` `!whatasave` `!calculated` `!savage` `!closeone` `!okay` `!faking` `!gg` `!ez` `!wow` `!noproblem` `!thanks`, free, and three of the same one inside six seconds earns CHAT DISABLED FOR 4 SECONDS.
- **More town lines.** EverQuest, Ultima Online and 80s to 2000s pop culture jokes for the villagers (76 new lines, same rules: never a hint).

## 2.1.2 — 2026-09-12

- **Enemy reshuffler** (Lane's ask): `!reshuffle` in chat, or RESHUFFLE ENEMIES on the randomizer page, re-rolls the seed's enemy randomizer mid-run. Items, spells, palaces and towns stay where the seed put them; ground, flying and spawner slots keep their kind; the next screen uses the new roll and it survives a restart. Refuses with a reason on a seed without enemy randomization.

## 2.1.1 — 2026-09-12 (hotfix)

Ten fixes from a code review of the 2.1.0 rounds:

- `!stasis` ends on death or a room change; it used to teleport the respawned Link to the old spot every frame.
- Points are only charged when a command actually fires (not when it is refused for VS mode, challenge, no battle screen, no palace, unknown enemy), and a broke viewer's refused command no longer arms the cooldown for everyone.
- Checkpoints write their own file; the real save slot and the randomizer data/spoiler files are never touched.
- `!crush` is palaces only (a landed block writes palace tiles) and never kills hunt objects or a boss head.
- `!ghost` fades every enemy type, not just the few drawn through the generic path.
- `!shrink` / `!grow` hit boxes match for fire ropes and challenge triggers too.
- The Zelda 1 item jingle replaces the pickup fanfare instead of playing over the music; `loz_jingle=0` in `twitch_config.txt` restores the theme's own.
- Long toast titles wrap onto a second line instead of being cut.
- No blank "KILLED BY" plate in the first 90 seconds after launch.
- Version tag on the title screen, `!version` in chat, versioned zip names.

## 2.1.0 — 2026-09-12

The big one. Everything below is on top of 2.0.x.

**Chat jokes.** Every idle villager, sign, healer and story-recorder has alternate lines picked at random, with chatter names and the current boss dropped in. OPTIONS → TWITCH → CHAT JOKES: CLEAN (default), DIRTY, NORMAL. Hints and quest lines never change. Lines live in `dialogue_jokes.txt`; a copy in `%LOCALAPPDATA%\ZALiA\` overrides it.

**Toasts.** Console-style plates bottom-left replace the green text: chat verbs, NOW PLAYING, kills, link status. A command on cooldown answers with how long to wait. `!freeze` says how many it froze; the death plate says who killed you and who was healing you.

**Flawless boss kill.** The real Mortal Kombat II FLAWLESS VICTORY, then FATALITY or FRIENDSHIP, with the arcade announcer. `!finisher` tests it.

**New chat commands.** `!stasis` (Link frozen in place, mid-air included), `!challenge` (palace only: flipped until you leave, four hearts max, no helpful commands), `!disorient` (confuse plus up/down), `!tax` (a cut of your XP), `!dmgup`, `!attrition`, `!ghost`, `!crush` (drops a palace block; falling blocks now kill what is under them), `!meth` (moon + jump + speed), `!quantumentangle`, `!help` (the command card on screen), `!song`, `!link`. `!swarm` off a battle screen waits for the next one. `!dark` says when a room has no dark version. Aliases for every typo Lane's chat has actually typed.

**Checkpoints.** A copy of the live save every 60 seconds, every item and every level-up into `checkpoints\` next to the saves, newest 30 kept. CHECKPOINTS row on the TWITCH page.

**Points economy.** Off by default. Viewers earn 1 point per message (6 a minute max) and 5 every 5 minutes while chatting; every command has a price. `!points` shows a balance. POINTS ECONOMY row on the TWITCH page.

**Music.** 116 new tracks in the NES MIX pools: 84 NES and SNES (Ninja Gaiden II, Faxanadu, Crystalis, Shatterhand, Journey to Silius, Gimmick!, Batman, Little Samson, StarTropics, Guardian Legend, Castlevania III, Bucky O'Hare, Metal Storm, Super C, Kid Icarus, Chrono Trigger, Super Metroid, FF6, ActRaiser, Super Castlevania IV, Mega Man X, Demon's Crest) and 32 Mega Man (1 through 6). Kick Master's track with game sounds baked in is gone. Main items play the Zelda 1 treasure fanfare.

**Fixes from the 09-11 stream.** `!tiny` `!huge` `!filp` `!span` `!restore` `!gorilla` `!steal` work over chat; `!deny downstab` / `crouchstab` / `upstab` mean what they say; `!root` is 7 to 12 s; chat auto-connects on boot and reconnects on its own; `!arise` toggles, `!link` forces Link; typing into the key-4 note box no longer triggers dev hotkeys; bigger run timer; a warning before walking into the Maze Island palace without REFLECT.

**Credits.** HoverBat's patrons and thanks kept as his; the port's own supporters (LANEAGE, DOW_PY72O, (DR)MR.Munib) as their own section, with the Patreon address.

**Tools.** `GRAB_LOGS.bat` in the game folder zips logs, saves and marked spots to the desktop for bug reports.

## 2.0.x — 2026-06 to 2026-09-11

The GameMaker 2026 port itself, plus (in order): 2-player co-op fairy, display modes and the CRT shader, the NES jukebox, gamepad calibration and rebinding, the stream tracker page, the in-game Twitch IRC client and the first ~50 chat verbs, channel-point redeems, the QOL and HUD additions, the room and overworld sweep harness, and the mark-and-replay bug capture keys. Full detail is in the commit history on the `source` branch.
