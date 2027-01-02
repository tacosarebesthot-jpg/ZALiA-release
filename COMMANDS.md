# ZALiA chat commands

<!-- VERSION: 2.1.19 -->
**Current for ZALiA 2.1.19.** This page is checked against the game code before every
release (`_scripts/check_commands_doc.py`), so if the game has a command, it is on this page.
`!version` in chat tells you which build the streamer is running.

Type `!verb [arg]` in the streamer's Twitch chat. Aliases are in (brackets). A typo gets a
"did you mean" hint. Timed effects last the streamer's EFFECT LENGTH setting (5-60 s,
default 5) unless noted; most timed verbs take a number of seconds, capped at 60.
A shared cooldown (10 s default) throttles all of chat and each chatter also has their own (30 s default).
When the POINTS ECONOMY is on most verbs cost points and `!points` shows your balance.
Free for everyone: `!help` `!points` `!top` `!kills` `!np` `!version` `!suggest` `!link`
`!vote` `!say`, the joke plates and the Rocket League plates. `!help hurt` (or `chaos`, `mobs`, `fun`,
`rl`, `mods`) shows one page; plain `!help` draws the full card only if the streamer has HELP CARD on.

**StreamElements grabs some of these on Lane's channel** (!bet !points !top !commands). Every verb also works
with a `z2` prefix, so type `!z2bet`, `!z2points`, `!z2top` (or `!z2anything`) and the game answers.

## Prices (when POINTS ECONOMY and COMMAND PRICES are on)

| Points | Commands |
|---|---|
| 5 | `!flame` `!taunt` `!heylisten` `!disco` `!shake` `!music` |
| 10 | `!hurt` `!drain` `!flip` `!moon` `!shrink` `!grow` `!quantumentangle` `!present` `!sleigh` `!song` and anything not listed |
| 15 | `!mp` `!jump` `!life` `!fire` `!thunder` `!enigma` `!summon` `!spell` `!catslap` `!slow` `!spawn` `!adhd` `!confuse` `!dark` `!ice` `!party` `!speed` |
| 20 | `!heal` `!protect` `!reflect` `!arise` `!curse` `!root` `!boulder` `!rust` `!stasis` `!trickortreat`, the MK2 splash words |
| 25 | `!freeze` `!swarm` `!slimed` `!deny` `!undeny` `!disorient` `!ghost` `!crush` |
| 30 | `!invuln` `!poison` `!steal` `!tax` `!dmgup` `!attrition` `!toasty` `!haunt` (free in Halloween week) |
| 35 | `!ambush` |
| 40 | `!refill` `!flute` `!beef` `!meth` |
| 50 | `!prison` `!challenge` `!reshuffle` |
| 60 | `!1up` `!smite` `!flashbang` |

You earn 1 point per message (up to 6 a minute) and 5 every 5 minutes while chatting.

## Help the runner

- `!heal [n]` full HP, or n quarter-boxes. `!mp [n]` full MP, or n points. `!refill` (`!restore` `!fairy` `!fary`) both.
- `!1up` +1 life. `!invuln [s]` invincible. `!link` (`!unchicken`) end a chat chicken early.
- `!protect` `!reflect` `!jump` `!life` `!fire` `!thunder` `!enigma` `!summon` cast that spell for real, and like a real cast it lasts until the screen changes. Also `!spell <name>`.

## Hurt the runner

- `!hurt [n]` chip damage, 1-8 quarter-boxes, never lethal (stops at 1 HP). `!drain [n]` drain magic.
- `!poison` slow lethal HP drip (timed). `!curse` slow non-lethal drip (timed). `!attrition` (`!bleed` `!hunger`) life drips away, never kills (timed).
- `!tax [pct]` (`!xp` `!taxes`) take 10% of XP, or 1-50%. This one is permanent.
- `!dmgup` (`!doubledamage`) every hit on Link does double damage (timed). `!steal` (`!rob` `!thief` `!pickpocket`) borrow one item (timed).
- `!catslap [n]` three slaps that knock Link around, no damage. n = frames before the first slap (60 = 1 s, max 300).
- `!rust` the sword hits two attack levels lower (timed). `!adhd [s]` can't stop moving, and Up/Down do nothing (no crouch, no elevators) (timed).
- `!beef [s]` every mob on screen, bosses included, gets double HP, double damage and a 1.5x sprite. 40 points (timed).

## Chaos / screen (all timed)

- `!speed [s]` fast legs. `!slow` marsh-slow legs. `!shrink` (`!tiny` `!small`). `!grow` (`!huge` `!big`).
- `!flip` mirror the screen. `!confuse` swap LEFT/RIGHT. `!disorient` confuse plus swap UP/DOWN. `!party` disco plus flip.
- `!disco` color cycle. `!shake` screen shake. `!dark` darken the room: only in rooms with a dark version, anywhere else it waits for the next one.
- `!ice` (`!icefloor`) the floor is ice. `!moon` quarter gravity. `!root` can't walk or jump, can still swing.
- `!stasis [s]` (`!hold` `!freezelink`) freeze Link in place, 3 s default, max 10.
- `!deny <what> [s]` lock a move: spell / jump / stab / crouchstab / downstab / upstab / all. `!undeny [what]` (or `!deny <what> off`) lifts it.
- `!ghost` (`!invis`) enemies on screen turn nearly invisible.
- `!flashbang` (`!flash`) one white flash, every non-boss enemy on screen takes the smite hit.

## Mobs / dungeon master

- `!spawn <enemy> [n]` spawn up to 6. Roster: daira moblin grunt goriya zora stalfos stalfoon bat atta myu bot aneru aruroda bagin blooby boon bubble capper deeler doomknocker fokka fokkeru gellzem geru rockgeru girubokku guma ironknuckle lowder magnot mago mau megmat moby octorok ra tektite wizard wosu eyenocc.
  Chat spellings: knight/iron/darknut = ironknuckle, wiz = wizard, bird = fokka, lizard = daira, spider = deeler, slime = bot, eye = eyenocc, rock = rockgeru, octo = octorok. `!gorilla` = `!spawn goriya`.
  More spellings that work: dair, mobl/mob, gori, stal/skeleton, ache (bat), slimes, bubbles, eyeball, fokker, ironknuckles, lizalfos, rockthrower, wizzrobe.
  Add a colour word for the version: `!spawn blue goriya 2` (blue/strong = hard, red/orange = weak, v2 = version 2). A version that does not exist becomes the nearest one. `!spawn random` rolls enemy and version.
- `!slimed [rank] [s]` slime rain: Bots drop from the top for s seconds, rank 1-3 sets the pace.
- `!swarm [1-6]` a pack of random enemies (default 3). Typed on the overworld or in a cutscene it is queued (up to 3) for the next battle screen.
- `!ambush [1-6] [s]` (`!hunt` `!blobs`) OVERWORLD ONLY: encounter blobs appear around Link and hunt him (default 3 blobs, 20 s, max 60), and a 3-boulder wall drops in front of him (Lane's rule: ambush and boulder together). Add `weak` for small ones: `!ambush 4 30 weak`. 35 points.
- `!boulder [1-5]` (`!rocks` `!roadblock`) OVERWORLD ONLY: a wall of boulders in front of Link (default 3). The hammer breaks them; they vanish when he leaves the overworld.
- `!flute` (`!warp` `!tp`) warp Link to a random town he has already visited. Off the overworld it waits until he is back on the map. 10 min cooldown for all of chat.
- `!prison` (`!jail` `!lockdown`) the room's exits lock: 3 waves of 3 random mobs, harder each wave. Not in boss rooms; dying or falling down a pit ends it. 10 min cooldown for all of chat.
- `!flame` (`!heckler`) a jumping flame with your name over it.
- `!taunt` (`!kahn`) Shao Kahn taunts Link. Follows the KAHN HECKLES row. 5 points.
- `!heylisten` (`!listen`) Navi says a line. Follows the NAVI VOICE row. 5 points.
- `!freeze` (`!stun`) freeze on-screen non-boss mobs (timed). `!smite` (`!clearscreen`) kill all on-screen non-boss mobs.
- `!crush` (`!drop` `!block`) a palace block falls from above Link (palaces only).
- `!arise` (`!chicken` `!cucco` `!cuco`) turn Link into a CHICKEN (timed). Needs CUCCO mode on that save.
- `!reshuffle` (`!reroll`) re-roll the seed's enemy randomizer mid-run (rando saves).
- `!challenge` (`!nomercy`) flipped screen, 4 hearts max, no helpful verbs until the runner leaves the palace. A death does not end it; a game over does. The streamer can switch it off (NO MERCY row).

## Fun / meta

- `!music <track>` play a jukebox track, part of the name is enough; `!music` alone shuffles. One song: the room's own music comes back when it ends. `!music metalxmas` plays a metal Christmas carol, `!music evilsanta` the Anti-Claus theme.
- `!song` (`!np` `!nowplaying` `!track` `!z2song`) what's playing.
- `!meth` moon plus jump plus speed. `!quantumentangle [s]` (`!qe`) one random effect (shake, disco, moon, shrink or grow); 3 s unless you give seconds.
- `!fatality` `!friendship` `!flawless` `!finisher` `!babality` fire the MK2 splash, no gameplay effect (`!babality` = jingle plus baby Link, `!finisher` = random).
- `!toasty` the MK2 Toasty head pops out of the corner, on its own. 30 points. Refused if the streamer has Toasty off.
- `!present [coal]` (`!gift`, `!presents`, `!treasurechest`, `!freeshit`, `!magicalsurprise`) Christmas only (Dec 1 to Jan 6, XMAS MODE row): a wrapped box drops in front of Link and opens into a P-bag, a magic jar, a fairy or an extra life. 1 in 4 is coal: a Santa Moblin. 10 points.
- `!say <text>` the Windows voice reads it out on stream. Only when the streamer has TTS on (off by default). Free; 200 characters, once per 30 s per chatter, 8 s between any two.
- `!sleigh` (`!santa` `!hohoho`): Christmas only. Santa's sleigh crosses the sky and drops one present over Link. Called on the overworld, the present lands on the next side-scroll screen. 60 s cooldown, 10 points.
- `!trickortreat` Halloween week only (Oct 24 to Nov 1, or any day with the HALLOWEEN row ON; never with it OFF): heads = full HP and MP, tails = two hearts gone and three Bubble skulls at the door. In VS CHAT and NO MERCY it is always the trick. One knock per chatter per 5 min.
- `!haunt` 20 s of `!dark` plus `!ghost`, three skulls and the Castlevania boss track. Any day; free during Halloween week.
- `!suggest <idea>` log an idea for the dev. `!points` (`!bal` `!pts`) your balance. `!top` (`!leaderboard`) richest chatters. `!kills` (`!blame`) who has killed the runner most.
- `!vote <x> <y> [s]` (`!poll`) chat picks between two effects, 20 s default (10-60). While it runs type `x` or `y` (or 1 / 2). Free to start, free to vote, free for the winner. A tie fires both. Example: `!vote dark flip 30`.
- `!bet <win|flawless|death> <n>` wager on the boss on screen. Pays 2x / 5x / 3x. Needs POINTS on and the CHAT BETS row. Example: `!bet flawless 50`.
- `!bounty <enemy> <n>` (5-100) 2x back when the runner next kills that enemy. Any `!spawn` name. Needs POINTS on and the BOUNTIES row (off by default).
- `!help` (`!cmds`) command help. `!version` (`!ver` `!build`) build info.
- `!donothing` `!rip` `!blip` `!coincidence` `!getfed` just toasts.

## Mods and the broadcaster

- `!shutup` (`!ttsstop`) stops the `!say` voice.
- `!ignore <name>` (`!mute`) that chatter is muted for the whole system: no commands, no votes, no points. Survives a restart. If you ignore yourself, typing `!unignore` brings you back; if someone else ignored you, only a mod can.
- `!unignore <name>` (`!unmute`) let them play again.
- Mods skip both cooldowns when the MODS SKIP COOLDOWN row is on.

## Rocket League quick chat

Plates only, always free, needs the ROCKET LEAGUE row on:
`!niceshot` `!whatasave` `!calculated` `!savage` `!closeone` `!okay` `!faking` `!gg` `!ez` `!wow` `!noproblem` `!thanks` `!mybad` `!sorry` `!omg` `!holycow` `!sick` `!needboost` `!igotit` `!taketheshot` `!thisisrl`

## Notes

- With HELPERS ONLY on (a streamer setting), chat can only help: nasty commands are refused and cost nothing.
- Bosses are never affected by `!freeze` `!smite` `!flashbang` `!ghost`.
- Effects end on death and on loading a file. The streamer turning TWITCH IRC off ends everything chat started.
- Runtime effects never write to the save. `!tax` is permanent.

Examples: `!heal 4` `!spawn moblin 3` `!swarm 5` `!spell fire` `!music forest` `!party 20`
