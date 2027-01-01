/// @description  twitch_apply(verb, arg, who, dur) -- dispatch a chat command to an EXISTING game lever
/// @param verb  command name (case-insensitive)
/// @param arg   command argument (amount / spell name / music name)
/// @param who   chatter name (for the toast + flame tag)
/// @param dur   duration in frames for timed effects (0/garbage -> default 300)
// ============================================================================
// TWITCH integration -- PHASE A dispatcher.
//
// Every verb drives a lever that already exists in the game. Effects are
// NON-PERSISTENT, REVERSIBLE and RUNTIME-ONLY -- nothing here ever touches the
// save file. Timed effects that don't self-revert push a {frames,restore[,reapply]}
// struct onto global.tw_active; twitch_tick() counts them down, re-asserts
// reapply-type effects each frame, and runs restore() on expiry.
//
// Whole thing is GATED on global.tw_enabled (defaults false in g_Create) so a
// stray drop file can never do anything until the system is explicitly enabled.
//
// Adding a verb = add one case below. That is the whole extension surface.
// Reversible (delete the 3 twitch_* scripts + their .yyp entries + the wiring).
// ============================================================================
function twitch_apply(_verb, _arg, _who, _dur) {

	// tw_apply_ok: did this call actually do something? twitch_irc_handle_line charges points
	// only when it did (round 10i). Every early return / refusal leaves it false.
	global.tw_apply_ok = false;

	// Master gate: OFF by default. Ignore everything unless explicitly enabled.
	if (!variable_global_exists("tw_enabled") || !global.tw_enabled) return;

	var _v     = tw_clean_command(_verb);
	var _who_s = string(_who);
	if (_who_s == "") _who_s = "chat";

	// Alias map -- real commands chat actually typed that died silently (mined from
	// 7 VOD chats, see CHAT_IDEAS_2026-09-10.md). Canonicalized BEFORE the VS gate
	// so a helpful alias can't sneak past it (restore -> refill gets blocked in VS
	// mode like refill itself). Joke verbs chat invented get a scripted answer
	// instead of a silent no-op.
	_v = tw_alias_verb(_v); // shared with the IRC gate (tw_irc_is_verb) -- see that function
	switch (_v)
	{
		case "gorilla":                                 _v = "spawn"; _arg = "goriya"; break; // "Lol ducking auto correct"
		case "donothing":   global.tw_toast = _who_s + " -> " + tw_pick(["absolutely nothing happened. effectfully.", "nothing. as requested.", "zero effect. 100% uptime."]); global.tw_toast_timer = 240; return;
		case "rip":         global.tw_toast = _who_s + " -> " + tw_pick(["F", "F. respects paid.", "F F F F F"]);                          global.tw_toast_timer = 240; return;
		case "blip":        global.tw_toast = _who_s + " -> " + tw_pick(["blip.", "bloop.", "blip. that is all."]);                      global.tw_toast_timer = 240; return;
		case "coincidence": global.tw_toast = _who_s + " -> " + tw_pick(["coincidence. or is it.", "coincidence? i think not.", "coincidence? yes."]);      global.tw_toast_timer = 240; return;
		case "getfed":      global.tw_toast = _who_s + " -> " + tw_pick(["later. maybe.", "the kitchen is closed.", "no food here. ask ganon."]);               global.tw_toast_timer = 240; return;
	}

	// ---- HELPERS ONLY (12-24, Lane 10-24 "help mode"): chat can only help. An ALLOW list, the other way round from
	// VS CHAT below: a new nasty verb must stay out by itself.
	if (variable_global_exists("tw_help_only") && global.tw_help_only && !tw_verb_is_friendly(_v, _arg))
	{
	    global.tw_toast       = _who_s + " -> " + _v + " REFUSED (HELPERS ONLY)";
	    global.tw_toast_timer = 180;
	    return;
	}

	// ---- VS CHAT MODE (2026-07-27) -----------------------------------------
	// Chat's goal is to kill the runner. Blocks every verb that HELPS -- healing,
	// mana, extra lives, shields, invulnerability, the summonable allies -- so
	// nobody can undo the damage their chat is doing.
	//
	// Deliberately a DENY list, not an allow list: there are ~50 verbs and more
	// get added, and a new hostile verb should work in vs mode the day it lands.
	// The failure mode of a missed entry is "one helpful verb slips through",
	// not "every new effect is silently dead".
	var _no_reprieve = (variable_global_exists("tw_vs_mode") && global.tw_vs_mode)
	                || (variable_global_exists("tw_challenge") && global.tw_challenge); // !challenge: no help for the whole palace
	if (_no_reprieve)
	{
	    // Codex 12-16: "!spell life" / "!spell protect" walked past this gate (it ran before the spell translation)
	    var _gate_v = _v;
	    if (_v == "spell" || _v == "magic")
	    {
	        var _ga = string_lower(tw_trim(string(_arg)));
	        if (tw_spell_bit(_ga) & (SPL_PRTC | SPL_JUMP | SPL_LIFE | SPL_FARY | SPL_RFLC | SPL_CUCO)) _gate_v = "heal"; // every spelling of a helping spell
	    }
	    switch (_gate_v)
	    {
	        case "heal": case "mp": case "refill": case "1up": case "life":
	        case "present": case "gift": case "presents": // 12-16 XMAS: jars, fairies and lives in a box are still help
	        case "sleigh": case "santa": case "hohoho": // 12-16 XMAS: the sleigh drops one of those boxes
	        case "fairy": case "fary": case "invuln": case "protect": case "prtc":
	        case "shield": case "reflect": case "rflc": case "arise":
	        case "cucco": case "cuco": case "chicken":
	        case "jump": case "restore": // helpful bare-spell / alias forms
	            global.tw_toast       = _who_s + " -> " + _v + ((variable_global_exists("tw_vs_mode") && global.tw_vs_mode) ? " BLOCKED (VS CHAT)" : tw_pick_main([" BLOCKED (CHALLENGE: NO REPRIEVE)", " BLOCKED. no mercy means it."]));
	            global.tw_toast_timer = 180;
	            return;
	    }
	}

	// Bare spell names: same deal as protect/shield/reflect below -- chat types the
	// spell's name as a verb (lane typed !enigma and !fire himself; both died).
	// Translate into the spell case so one implementation casts them all.
	if (_v == "fire" || _v == "thunder" || _v == "thun" || _v == "enigma"
	||  _v == "spel" || _v == "jump" || _v == "life" || _v == "summon" || _v == "summ")
	{
		_arg = _v;
		_v   = "spell";
	}

	// Bare spell names chat expects as verbs: StreamElements advertises
	// !protect !shield !reflect in its !cmds list, but only "!spell protect"
	// existed -- the bare forms fell through to "unknown" (dead advertised
	// commands, 2026-08-14/08-28 streams). Translate them into the spell case.
	// (The VS-mode deny list above already blocks these as helpful verbs.)
	if (_v == "protect" || _v == "prtc" || _v == "shield"
	||  _v == "reflect" || _v == "rflc")
	{
		_arg = _v;
		_v   = "spell";
	}

	// Duration (FRAMES) for timed effects. An explicit dur from the drop-file/bot
	// API still wins; when it is absent -- which is EVERY plain chat "!confuse" --
	// fall back to the owner's EFFECT LENGTH setting instead of a hardcoded 5s.
	//
	// This was the gap behind Lane's 2026-07-11 note: "some of the effects like
	// !confuse and !party didn't last long enough to do much to me". The options
	// menu let you set 5-60s, twitch_config.txt stored it, OptionsMenu_Twitch_update
	// even claimed "twitch_apply reads global.tw_effect_secs" -- but nothing here
	// ever read it, so the slider did nothing and every effect was always 5s.
	// (twitch_irc_handle_line ALSO used to hardcode a 300-frame dur, which kept
	// the IRC path pinned at 5s even after this read existed -- fixed there.)
	var _frames = tw_num(_dur, 0);
	if (_frames <= 0)
	{
	    var _secs = variable_global_exists("tw_effect_secs") ? global.tw_effect_secs : 5;
	    if (_secs <= 0) _secs = 5;
	    _frames = _secs * game_get_speed(gamespeed_fps);
	}

	// "!verb N" -> N SECONDS explicit duration on the pure timed verbs (Lane,
	// 2026-08-14: "only speed has that ability"). Parsed once here; verbs whose
	// arg means something else (spawn/swarm counts, music titles, spell names)
	// never read _arg_frames, so they are unaffected. Capped at 60s like speed.
	var _arg_secs   = tw_num(_arg, 0);
	if (_arg_secs > 60) _arg_secs = 60;
	var _arg_frames = (_arg_secs > 0) ? floor(_arg_secs * 60) : 0;
	if (_arg_frames > 0) _frames = _arg_frames;

	// numeric amount for stat verbs (defensive: tw_num never throws on a bad string)
	var _amt = tw_num(_arg, 0);

	// 69/420: his chat types these numbers unprompted (real mined quotes:
	// "!speed 69", then "!speed 67" to correct it). A numeric arg landing on
	// one of them gets a small nod on the toast. Nothing else changes.
	var _num_tail = tw_number_tail(_amt);

	// recognized-verb flag: the default/unknown case flips this false so the messenger
	// fairy below only heralds REAL commands, never a typo or stray drop file.
	var _known = true;
	global.tw_apply_refused = false; // set by a verb that bailed with its own toast (no palace, no battle screen...)
	// how many timed effects existed before this verb: whatever it pushes gets tagged with
	// the verb + chatter below, for the EFFECT TIMERS strip (tw_effects_draw)
	var _n_active_before = (variable_global_exists("tw_active") && is_array(global.tw_active)) ? array_length(global.tw_active) : 0;


	// feedback toast (plain ASCII arrow for default-font glyph safety; the
	// default case overrides it). Timer counted down in twitch_tick().
	global.tw_toast       = _who_s + " -> " + _v;
	global.tw_toast_timer = 180;

	switch (_v)
	{
		// ---- instant stat pokes (self-clamping via adjust_stat -> get_stat_max) ----
		// Bare "!heal"/"!mp" (no number) -> FULL restore of that meter (9999 clamps to
		// get_stat_max, like !refill); "!heal N" adds N. Bare "!hurt"/"!drain" -> a modest
		// 16-pt chip. Previously a bare verb gave _amt=0 -> adjust_stat(0,0) -> no-op.
		// EXPLICIT N on heal/hurt = QUARTER-HEART BOXES (SivUO, 09-04 stream: "!heal 1"
		// healed a sliver -- "I thought 1 would be 1 square"). 8 raw points = one
		// quarter box (16 = half a box, per lane's own on-stream read of a bare !hurt).
		// CAPS: "!hurt 999" used to zero the bar (adjust_stat clamps at 0, is_dead is only set
		// by a real hit) so the next touch killed -- while the docs promise "non-lethal" and
		// !kill was removed as too strong. N is 1..8 quarter boxes (two hearts) and the chip
		// never lands the last hit: floor at 1 HP like !curse. !drain caps at four bars of MP.
		case "heal":  if (instance_exists(f)) adjust_stat( (_amt > 0 ? _amt * 8 : 9999), 0); else global.tw_apply_refused = true; break;
		case "hurt":
			if (instance_exists(f))
			{
				var _chip = (_amt > 0) ? clamp(_amt, 1, 8) * 8 : 16;
				_chip = min(_chip, max(0, f.hp - 1));
				if (_chip > 0) adjust_stat(-_chip, 0);
				else
				{
					global.tw_toast       = _who_s + " -> " + tw_pick_main(["hurt: already at 1 HP", "hurt: already at 1 HP. have a heart.", "hurt: he is at 1 HP. leave him."]);
					global.tw_toast_timer = 180;
					global.tw_apply_refused = true;
				}
			}
			else global.tw_apply_refused = true;
			break;
		case "mp":    if (instance_exists(f)) adjust_stat(0,  (_amt > 0 ? _amt : 9999)); else global.tw_apply_refused = true; break;
		case "drain": if (instance_exists(f)) adjust_stat(0, -(_amt > 0 ? clamp(_amt, 1, 4 * Container_AMT) : 16)); else global.tw_apply_refused = true; break;

		case "1up":
			if (instance_exists(f) && variable_global_exists("pc_lives"))
			{   global.pc_lives = min(global.pc_lives + 1, f.LIVES_MAX);  }
			// MOD: on-screen confirmation toast — the life COUNT only draws on the pause/death
			// screen, so chat-driven 1ups looked like nothing happened mid-game.
			global.tw_toast       = _who_s + " -> " + tw_pick_main(["1UP", "1UP. he will waste it.", "1UP. one more death.", "1UP. chat is merciful."]);
			global.tw_toast_timer = 180;
			break;

		// ---- self-reverting timers (decremented by existing game code) -------------
		case "invuln":
			// update_game_timers.gml:18 ticks iframes_timer down to 0 on its own -- but NOT once
			// a frame: only when timer_b wraps, every timer_b_DURATION1+1 = 21 frames. Storing
			// FRAMES in it made the default 5 s !invuln last ~105 s, and "!invuln 60" 21 minutes
			// (the same unit mix-up !spawn's i-frames had). Convert to ticks; never shorten
			// i-frames he already has.
			if (instance_exists(global.pc) && instance_exists(g))
			{   global.pc.iframes_timer = max(global.pc.iframes_timer, ceil(_frames / (g.timer_b_DURATION1 + 1)));  }
			break;

		case "shake":
			// Surface_Step.gml:90 decrements ScreenShake_timer + clears strength on its own.
			if (instance_exists(g))
			{
				g.ScreenShake_timer      = _frames;
				g.ScreenShake_strength_x = 3;
				g.ScreenShake_strength_y = 3;
			}
			break;

		// ---- timed effects that need a revert entry on global.tw_active ------------
		case "dark":
			// update_rm_brightness() recomputes brightness from items/objects every
			// frame, so we re-force 0 each tick while active, then let it recompute
			// the real value once on restore. The tw_dark flag additionally makes
			// update_rm_brightness itself hold 0 (skip candle/object brightening) --
			// update_Pallete_1a runs AFTER twitch_tick in the frame and its recompute
			// otherwise stomped the forced 0 before anything drew, so !dark never
			// visibly darkened anything (Lane's 08-14 stream).
			if (instance_exists(g))
			{
				// Lane 09-11 (0:40:33): say when this room simply has no dark palette. The
				// effect still arms, so it lands in the next room that has one.
				if (instance_exists(p) && p.pal_rm_dark_idx < 0)
				{
					global.tw_toast       = _who_s + " -> dark: not here. next room.";
					global.tw_toast_timer = 240;
				}
				global.tw_dark = true;
				set_rm_brightness(0);
				array_push(global.tw_active, {
					frames  : _frames,
					reapply : function() { global.tw_dark = true; if (instance_exists(g)) set_rm_brightness(0);   },
					// update_rm_brightness reads bare instance vars (pal_rm_dark_idx) that live on
					// the palette instance `p`; called from this struct method, self == the struct,
					// so it must run in p's scope or it throws "struct.pal_rm_dark_idx not set".
					restore : function() {
						global.tw_dark = false; // cleared BEFORE the recompute so the room returns to natural brightness
						if (instance_exists(g) && instance_exists(p)) with (p) update_rm_brightness();
					}
				});
			}
			break;

		case "flip":
			// FUN: mirror the screen HORIZONTALLY for the duration. Pure draw-time
			// transform -- Surface_Draw_End presents the application surface with a
			// negative x-scale while the flag is set, touching NO game state, so the
			// revert just clears the flag (reapply re-asserts it against overlaps).
			global.tw_flip = true;
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() { global.tw_flip = true;  },
				restore : function() { global.tw_flip = false; }
			});
			break;

		case "steal": case "rob": case "thief": case "pickpocket":
			if (!instance_exists(f) || !instance_exists(g)) { global.tw_apply_refused = true; break; }
			// HOSTILE: chat temporarily TAKES one of your items.
			//
			// Picks from what you ACTUALLY HOLD, so early-game chat cannot steal a
			// candle you never found and produce a no-op that looks broken. Bits are
			// the real, obtainable set -- deliberately not a range, because TABLET,
			// MELODY and FEATHER are registered but never spawn (see the tracker's
			// ITEMS table), and "stealing" one would be invisible and confusing.
			//
			// Restores by OR-ing the bit back rather than reassigning f.items, so
			// anything picked up DURING the theft survives. Two overlapping steals of
			// different items also both restore correctly; two of the SAME item are
			// prevented below, since the second would capture an already-stolen bit
			// and give it back early.
			// POOL NARROWED (v2.1.6): keep ONLY bits that gate a visible, live-checked
			// feature, so every steal LANDS -- candle (dark rooms), glove, raft, boots
			// (water), flute (warp), hammer, bracelet, lvl2 sword (pierce: Aruroda /
			// Girubokku / waterfall cutscene), shield (projectile block: Daira / Geru /
			// projectiles), ring (fall damage, FallScene). Quest/trade bits (FRY1 MASK
			// BOOK MEAT NKLC NOTE MIRR TRPH MEDI CHLD BTL1 SKEY) gate nothing live, so
			// stealing them read as broken (Sep-18 task). CROSS is out by Lane's own
			// ruling ("not a big thing to worry about") -- its only live check is Moa
			// visibility (Moa_update), so outside Moa screens it is a no-op.
			var _steal_pool = [
			    ITM_CAND, ITM_GLOV, ITM_RAFT, ITM_BOOT, ITM_FLUT,
			    ITM_HAMM, ITM_BRAC, ITM_SWRD, ITM_SHLD, ITM_RING
			];
			var _held = [];
			for (var _si = 0; _si < array_length(_steal_pool); _si++)
			{
			    var _sb = _steal_pool[_si];
			    // skip anything a still-running steal already took
			    if (!(f.items & _sb)) continue;
			    if (variable_global_exists("tw_stolen") && (global.tw_stolen & _sb)) continue;
			    array_push(_held, _sb);
			}

			if (array_length(_held) == 0)
			{
			    global.tw_toast       = _who_s + " -> " + tw_pick_main(["NOTHING TO STEAL", "NOTHING TO STEAL. sad."]);
			    global.tw_toast_timer = 180;
			    global.tw_apply_refused = true; // no charge for a no-op
			    break;
			}

			if (!variable_global_exists("tw_stolen")) global.tw_stolen = 0;

			// 10-24 VOD: "!steal candle" (2:11:08) and "!steal boots" (2:12:33) -- the word was
			// ignored and a random held item went. Honor a named item when Link holds it (and no
			// steal already has it); anything else, or no word, stays random.
			var _bit  = -1;
			var _want = string_lower(string(_arg));
			if (_want != "")
			{
			    var _steal_names = [
			        ["candle", ITM_CAND], ["glove", ITM_GLOV], ["raft", ITM_RAFT], ["boot", ITM_BOOT], ["flute", ITM_FLUT],
			        ["hammer", ITM_HAMM], ["brac", ITM_BRAC], ["sword", ITM_SWRD], ["shield", ITM_SHLD], ["ring", ITM_RING]
			    ];
			    for (var _sn = 0; _sn < array_length(_steal_names) && _bit == -1; _sn++)
			    {
			        if (string_pos(_steal_names[_sn][0], _want) <= 0) continue;
			        for (var _sh = 0; _sh < array_length(_held); _sh++)
			        {   if (_held[_sh] == _steal_names[_sn][1]) { _bit = _held[_sh]; break; }  }
			    }
			}
			if (_bit == -1) _bit = _held[irandom(array_length(_held) - 1)];

			// Readable name for the toast. There is NO bit->name key in dm_ITEM, so go
			// bit -> object -> object name -> item TYPE, which is the display word
			// ("_CANDLE"). Checked against g_Create's registration block rather than
			// guessed; a wrong key here would silently read "AN ITEM" forever.
			var _sobj = val(g.dm_ITEM[? hex_str(_bit) + STR_Object], -1);
			var _name = "AN ITEM";
			if (_sobj != -1)
			{
			    var _stype = g.dm_ITEM[? object_get_name(_sobj) + STR_Item + STR_Type];
			    if (!is_undefined(_stype)) _name = _stype;
			}
			if (string_length(_name) > 0 && string_char_at(_name, 1) == "_")
			    _name = string_delete(_name, 1, 1);
			f.items       &= ~_bit;
			global.tw_stolen |= _bit;
			// 10-24 (owner): "!steal boots" did not stop Lane walking on water. The overworld
			// converts the boots water tiles into walkable tiles when it loads (g_Room_Start ->
			// Overworld_tile_change_2a), so Overworld_Step never looks at the bit again. Undo the
			// conversion now, redo it on restore (tw_boots_tiles).
			if (_bit == ITM_BOOT) tw_boots_tiles(false);

			array_push(global.tw_active, {
			    frames  : _frames,
			    bit     : _bit,
			    // No reapply: taking it once is enough, and re-clearing every tick
			    // would fight a legitimate re-pickup during the theft.
			    restore : function() {
			        f.items          |=  self.bit;
			        global.tw_stolen &= ~self.bit;
			        if (self.bit == ITM_BOOT) tw_boots_tiles(true);
			    }
			});

			global.tw_toast       = tw_pick_main([_who_s + " STOLE YOUR " + _name, _who_s + " BORROWED YOUR " + _name, _who_s + " YOINKED YOUR " + _name]);
			global.tw_toast_timer = 180;
			break;

		case "confuse":
			// FUN: "drunk" controls -- swap LEFT<->RIGHT player input for the duration.
			// Input_update2a mirrors Right/Left held+pressed+released while the flag is
			// set (before the derived bitfields are built). Reversible: clear the flag.
			// Lane (08-14 [4:52:06]): a fixed duration is gameable -- "I can literally
			// hold the other direction and then wait." So a BARE !confuse now rolls
			// 10-30s RNG; an explicit "!confuse N" (or drop-file dur) still sets N.
			if (_arg_frames > 0)           _frames = _arg_frames;        // explicit seconds
			else if (tw_num(_dur, 0) <= 0) _frames = 600 + irandom(1200); // bare -> 10-30s
			global.tw_confuse = true;
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() { global.tw_confuse = true;  },
				restore : function() { global.tw_confuse = false; }
			});
			break;

		case "disco":
			// FUN: brief HSV-cycling translucent colour overlay over the view. Draw-time
			// ONLY (Surface_Draw_End) -- deliberately does NOT touch the scene palette
			// (pal_swap_set fights update_scene_palette), so it cannot corrupt palette
			// state; the overlay simply stops drawing once the revert clears the flag.
			global.tw_disco = true;
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() { global.tw_disco = true;  },
				restore : function() { global.tw_disco = false; }
			});
			break;

		case "music":
			if (variable_global_exists("jukebox_names") && is_array(global.jukebox_names))
			{
				// rebuild the live playlist (matches the F-toggle path; resets idx to 0)
				if (variable_global_exists("jukebox_count") && global.jukebox_count > 0)
				{   jukebox_build_playlist();  }

				// Match on a normalised form (letters+digits only). The display names come
				// from the asset names, so they carry UNDERSCORES -- a raw substring test
				// meant chat had to type "bloodytears" and "!music bloody tears" never
				// matched anything. Normalising BOTH sides lets chat type it naturally:
				// "bloody tears", "BloodyTears" and "bloodytears" are now equivalent.
				var _names = global.jukebox_names;
				var _q     = tw_slug(_arg);
				// 10-24 VOD 3:03-3:05 (Dave): "!music mario2", "!music mario 2" found nothing. The
				// asset is mus_Super_Mario_Bros_2_..., slug "supermariobros2...", and "mario2" is not
				// a substring of "mariobros2". Short names chat actually types -> the slug they mean.
				switch (_q)
				{
					case "mario2": case "smb2": case "supermario2": case "mariobros2": _q = "supermariobros2"; break;
					case "mm2":    case "mega2":                                    _q = "megaman2";        break;
					case "drmario": case "dr":                                      _q = "drmario";         break;
					// 12-17 owner: the metal xmas easter egg (open-licence tracks, metal_import.py) and the Daze evil-Santa theme
					case "evilsanta": case "anticlaus": case "antiklaus": case "darksanta": _q = "xmasdazeanticlaus"; break;
					case "metalxmas": case "xmasmetal": case "metalchristmas": case "christmasmetal":
						if (variable_global_exists("tw_metal_xmas") && array_length(global.tw_metal_xmas) > 0)
							_q = tw_slug(string_delete(tw_music_on() ? tw_music_pick("CHAT_METAL", global.tw_metal_xmas, []) : global.tw_metal_xmas[irandom(array_length(global.tw_metal_xmas) - 1)], 1, 4)); /* 2027-01-01 MUSIC ORDER */
						break;
				}
				var _hit   = -1;
				if (_q != "")
				{
					// exact normalised name wins over a substring hit, so a short track
					// title can still be requested even when it is contained in a longer one
					for (var _ti = 0; _ti < array_length(_names); _ti++)
					{
						if (tw_slug(_names[_ti]) == _q) { _hit = _ti; break; }
					}
					if (_hit < 0)
					{
						for (var _ti = 0; _ti < array_length(_names); _ti++)
						{
							if (string_pos(_q, tw_slug(_names[_ti])) > 0) { _hit = _ti; break; }
						}
					}
				}

				// no arg / "random" / "shuffle" -> pick a random REAL track so Smoken's
				// dead-chat "change the music" actually shuffles SONGS (not a fixed jingle/FX).
				// Halloween week (owner 10-28): a bare / random !music shuffles only the Castlevania tracks,
				// and "!music spooky" (or halloween / cv) does that any day of the year.
				var _spooky = (_q == "spooky" || _q == "halloween" || _q == "cv" || _q == "castlevania" || _q == "scary");
				if (_hit < 0 && array_length(_names) > 0
				&& (_spooky || ((_q == "" || _q == "random" || _q == "shuffle") && tw_halloween())))
				{
					var _cv = [];
					for (var _ci = 0; _ci < array_length(_names); _ci++)
					{   if (string_pos("castlevania", tw_slug(_names[_ci])) > 0) array_push(_cv, _ci);  }
					if (array_length(_cv) > 0) _hit = tw_music_on() ? tw_music_pick("CHAT_CV", _cv, []) : _cv[irandom(array_length(_cv) - 1)]; /* 2027-01-01 MUSIC ORDER */
					else if (_spooky) _q = ""; // no Castlevania tracks in this build: fall through to a plain shuffle
				}
				if (_hit < 0 && array_length(_names) > 0
				&& (_q == "" || _q == "random" || _q == "shuffle"))
				{
					if (tw_music_on()) /* 2027-01-01 MUSIC ORDER: every song once before a repeat */
					{
						var _every = array_create(array_length(_names));
						for (var _mi = 0; _mi < array_length(_names); _mi++) _every[_mi] = _mi;
						_hit = tw_music_pick("CHAT", _every, []);
					}
					else _hit = irandom(array_length(_names) - 1);
				}

				if (_hit >= 0)
				{
					global.jukebox_idx = _hit;
					global.jukebox_on  = true;
					jukebox_play();
					// 10-24 (Gainey 1:16:39 "rip megaman tunes", 1:36:25 "still did not play the whole
					// song damnit claude"): the request ran for the EFFECT LENGTH setting (5-60 s) and
					// then handed the room music back. A request is a song: it plays once through, the
					// track's own length (looping tracks: one pass), then the room music returns.
					var _ta   = (is_array(global.jukebox_assets) && _hit < array_length(global.jukebox_assets)) ? global.jukebox_assets[_hit] : -1;
					var _tsec = (_ta != -1 && audio_exists(_ta)) ? audio_sound_length(_ta) : 0;
					if (_tsec > 0) _frames = ceil(_tsec * 60) + 30;
					// SECOND cut-off cause (owner 10-28: "it has been cutting off the last 3 weeks"):
					// Audio_Room_Start stops the whole music group when a screen with a different theme
					// loads, and any other music-group play (item jingle, fanfare) does the same through
					// aud_play_sound. Nothing restarted the jukebox track, and jukebox mode blocks the
					// room music, so the song died and silence followed until the timer ran out. The
					// reapply below remembers the track position every frame and, once the room change
					// or jingle is over, starts the same track again from that spot.
					global.tw_music_hold = true; // chat owns the jukebox for ONE track: no auto-advance (Surface_Draw_GUI_End)
					array_push(global.tw_active, {
						frames  : _frames,
						idx     : _hit,
						len     : _tsec,
						pos     : 0,
						hold    : 0,
						reapply : function() {
							if (!variable_global_exists("jukebox_on") || !global.jukebox_on) { self.frames = 0; return; } // the player toggled the jukebox off: let go
							// 11-20 VOD (Lane 1:32 "every time it changes songs it restarts"; Gainey "!music is fucked"):
							// when the requested track ended, the jukebox's own auto-advance (JB_ADVANCE, the
							// default) started the NEXT track the same frame, and this reapply saw "still playing"
							// and kept extending the clock, so one !music became a permanent jukebox session.
							// The request is for ONE track: the moment the jukebox is on any other index, let go.
							if (!variable_global_exists("jukebox_idx") || global.jukebox_idx != self.idx) { self.frames = 0; return; }
							var _ji = variable_global_exists("jukebox_inst") ? global.jukebox_inst : 0;
							if (_ji && audio_exists(_ji) && audio_is_playing(_ji))
							{
								self.pos  = audio_sound_get_track_position(_ji);
								self.hold = 0;
								// the clock only runs while the song does: a pause for a room change does not eat the song
								if (self.len > 0) self.frames = max(self.frames, ceil((self.len - self.pos) * 60) + 30);
								return;
							}
							// stopped under us. If it reached its own end, the request is done: hand the room music back.
							if (self.len > 0 && self.pos >= self.len - 1) { self.frames = 0; return; }
							// otherwise wait for the room change / the other music to finish, then resume
							if (!instance_exists(g) || g.ChangeRoom_timer > 0 || g.cutscene) return;
							if (instance_exists(Audio) && Audio.mus_rm_inst && audio_exists(Audio.mus_rm_inst) && audio_is_playing(Audio.mus_rm_inst)) return;
							if (self.hold > 0) { self.hold--; return; }
							self.hold = 30; // one attempt per half second, so a jingle that starts late is not fought
							global.jukebox_idx = self.idx;
							jukebox_play();
							var _nj = variable_global_exists("jukebox_inst") ? global.jukebox_inst : 0;
							if (_nj && audio_exists(_nj) && self.pos > 0 && self.pos < self.len) audio_sound_set_track_position(_nj, self.pos);
						},
						restore : function() {
							// a later !music took the jukebox over: leave it to that request
							if (variable_global_exists("jukebox_idx") && global.jukebox_idx != self.idx && global.jukebox_on) return;
							global.tw_music_hold = false;
							// mirror the jukebox toggle-OFF path: stop our track so
							// Audio_update_2 re-plays the normal room music next frame.
							global.jukebox_on = false;
							if (variable_global_exists("jukebox_inst")
							&&  global.jukebox_inst
							&&  audio_exists(global.jukebox_inst)
							&&  audio_is_playing(global.jukebox_inst))
							{   audio_stop_sound(global.jukebox_inst);  }
							global.jukebox_inst = 0;
						}
					});
				}
				else if (_q != "")
				{
					// v2.1.7: a miss used to be SILENT (Gainey 09-18, "!music punch out"
					// x3 then "rip srry wanted the msuic and i faield lol"). Say why, and
					// refuse so the points economy never charges for it.
					global.tw_toast       = _who_s + " -> '" + string(_arg) + tw_pick_main(["'? no match. try !music", "'? wrong jukebox."]);
					global.tw_toast_timer = 240;
					global.tw_apply_refused = true;
				}
			}
			else global.tw_apply_refused = true; // no jukebox loaded: nothing happened, nothing to pay for
			break;

		case "shrink":
		case "grow":
			// PC may reset its own scale, so re-assert each tick; restore 1 on revert.
			if (instance_exists(global.pc))
			{
				var _sc = (_v == "grow") ? 1.5 : 0.6;
				global.pc.tw_scale_mul = _sc;
				global.pc.tw_scale_mul = _sc;
				array_push(global.tw_active, {
					frames  : _frames,
					sc      : _sc,
					reapply : function() { if (instance_exists(global.pc)) { global.pc.tw_scale_mul = self.sc; global.pc.tw_scale_mul = self.sc; } },
					restore : function() { if (instance_exists(global.pc)) { global.pc.tw_scale_mul = 1;       global.pc.tw_scale_mul = 1;       } }
				});
				// "!grow 999": the number is SECONDS (capped at 60) -- say so, chat kept guessing
				global.tw_toast       = tw_pick_main([_who_s + " -> " + _v + " " + string(round(_frames / 60)) + "s", _who_s + " -> " + _v + " " + string(round(_frames / 60)) + ((_v == "grow") ? "s. big link energy." : "s. fun size.")]);
				global.tw_toast_timer = 180;
			}
			break;

		case "slow":
			// control_MOVE1 = the "slow walk" control bit (PC_init.gml:710). Re-assert
			// each tick (PC rebuilds control during movement); clear the bit on revert.
			//
			// OVERWORLD FIX: control_MOVE1 is inert on the overworld -- Link is driven there
			// by OVERWORLD.move_spd / move_speed, which Overworld_Step RECOMPUTES every step
			// from the tile underfoot (swamp -> MOVE_SPD_2, else MOVE_SPD_1). So the bit alone
			// did nothing outside side-scroll rooms. Force swamp speed in the reapply closure
			// too: because it re-runs each tick it also survives a screen/room change, which is
			// the other half of the reported bug. No restore needed for the overworld half --
			// Overworld_Step writes the correct value again on the next frame by itself.
			if (instance_exists(global.pc))
			{
				var _bit = global.pc.control_MOVE1;
				global.pc.control |= _bit;

				var _ow_slow = function() {
					if (instance_exists(global.OVERWORLD) && instance_exists(g) && g.room_type == "C")
					{
						global.OVERWORLD.move_spd   = global.OVERWORLD.MOVE_SPD_2;
						global.OVERWORLD.move_speed = global.OVERWORLD.move_SPEED2;
					}
				};
				_ow_slow();

				array_push(global.tw_active, {
					frames  : _frames,
					bit     : _bit,
					ow_slow : _ow_slow,
					reapply : function() {
						if (instance_exists(global.pc)) global.pc.control |=  self.bit;
						self.ow_slow();
					},
					restore : function() { if (instance_exists(global.pc)) global.pc.control &= ~self.bit;  }
				});
			}
			break;

		case "speed":
			// hspd_max is recomputed during movement, so re-assert the bumped value
			// each tick; restore the prior cap on revert.
			// DURATION: "!speed N" -> N SECONDS (arg parsed here, x60 -> frames). No/blank/bad
			// arg -> 10s default. Capped at 60s so chat can't lock a permanent buff. This
			// overrides the generic _dur (IRC always passes 300); the drop-folder path can
			// still pass its own dur, but the arg wins when present.
			if (instance_exists(global.pc))
			{
				var _spd_secs   = tw_num(_arg, 0);
				var _spd_frames  = (_spd_secs > 0) ? floor(_spd_secs * 60) : 600; // default 10s
				if (_spd_frames > 3600) _spd_frames = 3600;                       // cap 60s

				// _prev normalized: hspd_max is base*current multiplier (PC_update_1 folds
				// tw_speed_mul in every frame), so a re-fire while !speed is already live
				// must NOT read the already-boosted value or each re-fire compounds 1.5x
				// again (1.5 -> 2.25 -> ...).
				var _prev = global.pc.hspd_max / max(global.pc.tw_speed_mul, 0.1);
				var _fast = _prev * 1.5;
				global.pc.tw_speed_mul = 1.5;
				array_push(global.tw_active, {
					frames  : _spd_frames,
					fast    : _fast,
					prev    : _prev,
					speed   : true,
					reapply : function() { if (instance_exists(global.pc)) { global.pc.tw_speed_mul = 1.5; global.pc.hspd_max = self.fast; } },
					// Codex 12-16: a second !speed used to die with the first one's expiry; the multiplier follows the surviving entries
					restore : function() {
						if (!instance_exists(global.pc)) return;
						var _more = false;
						for (var _k = 0; _k < array_length(global.tw_active); _k++) { var _o = global.tw_active[_k]; if (_o != self && is_struct(_o) && variable_struct_exists(_o, "speed") && _o.frames > 0) _more = true; }
						global.pc.tw_speed_mul = _more ? 1.5 : 1;
					}
				});
				global.tw_toast       = tw_pick_main([_who_s + " -> speed " + string(_spd_frames div 60) + "s", _who_s + " -> speed " + string(_spd_frames div 60) + "s. gotta go fast."]);
				global.tw_toast_timer = 180;
			}
			break;

		case "spell":
			// CAST the named spell for real via the game's own cast_spell() lever, so its
			// VISUAL / active effect actually shows (PROTECT shield, REFLECT, FAIRY->cucco,
			// FIRE bolt, THUNDER, ENIGMA, etc.) -- the old version only swapped the queued
			// icon and nothing happened. No ownership gate (chat chaos): casting drives the
			// effect directly. Persistent spells (PROTECT/REFLECT/JUMP/FAIRY) stay in
			// g.spells_active = visible for the duration; we clear that bit on revert UNLESS
			// it was already active (never strip a form/shield the player set). Instant
			// spells self-clear in update_spell_effects, so the revert entry is a harmless
			// no-op for them.
			if (instance_exists(g) && instance_exists(global.pc))
			{
				var _spellbit = tw_spell_bit(string_lower(string(_arg)));
				if (_spellbit != 0)
				{
					var _was_active = (g.spells_active & _spellbit) != 0;
					// 10-24 VOD 2:24:13, Lane: "I tried to do jump, and then he did spell fire, and it
					// actually changed my menu." cast_spell() also writes g.spell_selected (the player's
					// cursor), so a chat cast moved his selection. Put it back after the cast.
					var _sel_keep = g.spell_selected;
					cast_spell(_spellbit);
					g.spell_selected = _sel_keep;
					// 11-20 VOD 1:17 (Lane: "the jump will wear off, huh? ... regular spells in the game last
					// the whole screen"), owner 11-21: a chat cast lasts like a real cast. The game itself clears
					// spells_active on every screen change (g_Room_Start), and instant spells clear their own
					// bit, so the entry simply ends the moment the bit is gone. FAIRY keeps the effect length
					// (the chicken has its own rules, see !arise).
					array_push(global.tw_active, {
						frames  : (_spellbit == SPL_FARY) ? _frames : 60 * 60 * 10,
						bit     : _spellbit,
						was_act : _was_active,
						reapply : function() { if (!instance_exists(g) || !(g.spells_active & self.bit)) self.frames = 0; },
						restore : function() { if (instance_exists(g) && !self.was_act) g.spells_active &= ~self.bit; }
					});

					// ENIGMA (SPL_SPEL) -- turn mobs into Bots. The stock update_spell_effects
					// loop BREAKS on the first non-reacting entry in go_mgr.dl_gob1, so with a
					// twitch-spawned mob / the herald fairy in the list it can bail before it
					// reaches the real enemies -> "nothing changed". Do it robustly here over
					// ALL on-screen reacting NON-boss enemies (continue, not break), then consume
					// the bit so the stock loop doesn't re-run. Mirrors the stock react_spell
					// switch (1->Bot, 2->Ache, 3->RestoreFairy).
					if (_spellbit == SPL_SPEL)
					{
						g.spells_active &= ~SPL_SPEL;
						with (Enemy)
						{
							if (is_ancestor(object_index, Boss)) continue;
							if (!state) continue;
							if (!variable_instance_exists(id, "react_spell") || !react_spell) continue;
							GO_update_cam_vars();
							if (!ocsHV3(id)) continue;

							timer = 0;
							state = 0;

							var _eo, _ev;
							switch (react_spell)
							{
								case 2:  _eo = Ache01; _ev = 1; break;
								case 3:  _eo = ReFaA;  _ev = 1; break;
								default: _eo = Bot_A;  _ev = 1; break;
							}

							var _eobjver = object_get_name(_eo) + hex_str(_ev);
							var _ePI     = val(g.dm_go_prop[?_eobjver + STR_pal_idx], palidx_def);
							g.go_mgr.uIdxSwap_gob = update_idx;
							with (GameObject_create(xl, yt, _eo, _ev, -1, _ePI))
							{
								if (is_ver(id, Bot_A, 1)) hp = 0;
							}
						}
					}

					global.tw_toast       = _who_s + " -> spell " + string(_arg);
					if (irandom(2) == 0)
					{
						switch (_spellbit)
						{
							case SPL_FARY: global.tw_toast = _who_s + " -> spell fairy. bye."; break;
							case SPL_JUMP: global.tw_toast = _who_s + " -> spell jump. boing."; break;
							case SPL_THUN: global.tw_toast = _who_s + " -> spell thunder. everything dies."; break;
							case SPL_RFLC: global.tw_toast = _who_s + " -> spell reflect. carock hates it."; break;
							case SPL_SPEL: global.tw_toast = _who_s + " -> spell enigma. nobody knows."; break;
						}
					}
					global.tw_toast_timer = 180;
				}
				else
				{
					// v2.1.7: "!spell <garbage>" was silent. List the vocabulary (the bare
					// names also work as verbs, !fire etc., so this is all of it).
					if (_arg == "")
						global.tw_toast = _who_s + " -> " + tw_pick_main(["spell: which one? fire, life, jump...", "spell: use your words."]);
					else
						global.tw_toast = _who_s + " -> '" + string(_arg) + tw_pick_main(["'? try fire or life.", "' is not a spell. yet."]);
					global.tw_toast_timer = 300;
					global.tw_apply_refused = true;
				}
			}
			break;

		// 12-19 (12-18 VOD 3:47 owner: "add taunt to use Shao Kahn please"): one Kahn line on demand.
		// Follows the KAHN HECKLES row; never the same line twice running.
		case "taunt":
			if (variable_global_exists("tw_kahn") && !global.tw_kahn)
			{
				global.tw_toast = _who_s + " -> " + tw_pick_main(["taunt: KAHN HECKLES is off", "no taunt. kahn is muted."]); global.tw_toast_timer = 180;
				global.tw_apply_refused = true;
				break;
			}
			var _kp = TW_KAHN_HIT, _kh = [];
			for (var _ki = 0; _ki < array_length(_kp); _ki++)
			{
				var _ka = asset_get_index(_kp[_ki]);
				if (_ka >= 0 && audio_exists(_ka) && _kp[_ki] != global.tw_kahn_last) array_push(_kh, _kp[_ki]);
			}
			if (array_length(_kh) > 0)
			{
				global.tw_kahn_last = _kh[irandom(array_length(_kh) - 1)];
				aud_play_sound(asset_get_index(global.tw_kahn_last));
			}
			global.tw_toast       = _who_s + " -> " + tw_kahn_words((array_length(_kh) > 0) ? global.tw_kahn_last : "");
			global.tw_toast_timer = 180;
			break;
		// 12-19 (12-18 VOD 1:00 owner typed !heylissen): Navi speaks on demand. Follows the NAVI VOICE row.
		case "heylisten":
			var _ns = tw_navi_pick(false);
			if (tw_navi_say(_ns)) { global.tw_toast = _who_s + " -> " + ((_ns == "snd_navi_look") ? "LOOK!" : ((_ns == "snd_navi_hello") ? "HELLO!" : tw_pick_main(["HEY! LISTEN!", "HEY! LISTEN! (NO.)", "HEY! LISTEN! HE WONT."]))); }
			else { global.tw_toast = _who_s + " -> " + tw_pick_main(["navi: NAVI VOICE is off", "navi muted. youre welcome."]); global.tw_apply_refused = true; }
			global.tw_toast_timer = 180;
			break;

		case "flame":
		case "heckler":
			// spawn a jumping flame next to the PC, tagged with the chatter's name.
			// Same hostile-spawn window guard as !spawn/!swarm -- a Blaze loosed during
			// the boss-defeat tally/cutscene can hit the player exactly like a pack can.
			if (!tw_spawn_window_ok(_v, _who_s)) break;
			if (instance_exists(global.pc))
			{
				var _fe = GameObject_create(global.pc.xl + 24, global.pc.yt, Blaze01, 2);
				if (_fe != noone) with (_fe) chatter_name = _who_s;
			}
			break;

		// ---- GAME-MASTER / dungeon-master verbs: chat spawns enemies to harass --------
		case "spawn":
			// spawn N of a NAMED enemy next to the PC, toward its facing. Arg accepts an
			// optional COUNT: "!spawn moblin", "!spawn moblin 3", "!spawn 3 moblin", or
			// "!spawn 3" (count only -> default enemy). Count defaults to 1, capped at 6 so
			// chat can't flood a room. reuses the flame lever: GameObject_create(x,y,obj,1).
			if (!tw_spawn_window_ok(_v, _who_s)) break; // no hostile packs mid-cutscene/tally (see tw_spawn_window_ok)
			if (instance_exists(global.pc))
			{
				// parse name + optional numeric count out of the arg (order-independent)
				var _sp_name  = "";
				var _sp_cnt   = 1;
				var _sp_parts = string_split(string(_arg), " ");
				for (var _pi = 0; _pi < array_length(_sp_parts); _pi++)
				{
					var _tok = tw_trim(_sp_parts[_pi]);
					if (_tok == "") continue;
					if (string_digits(_tok) == _tok) _sp_cnt = floor(tw_num(_tok, 1)); // pure number -> count
					else if (_sp_name == "")         _sp_name = _tok;                  // first word -> name
				}
				if (_sp_cnt < 1) _sp_cnt = 1;
				if (_sp_cnt > 6) _sp_cnt = 6;

				// 10-24 (Gainey 2:36:10 "we need to expand the mob spawn list ... lots missing, aka color
				// variants"): the whole free-standing enemy table (tw_spawn_table), colour versions, and
				// "!spawn random". Words: a colour/strength word picks the version ("blue goriya" = the
				// strong one, "red"/"orange" = the weak one, "v2" = version 2); "random" rolls both.
				var _sp_ver   = 0;      // 0 = default (version 1)
				var _sp_words = string_split(string_lower(string(_arg)), " ", true);
				for (var _pw = 0; _pw < array_length(_sp_words); _pw++)
				{
					var _w = tw_trim(_sp_words[_pw]);
					if (_w == "blue" || _w == "strong" || _w == "hard" || _w == "big")   _sp_ver = 99; // = highest version
					if (_w == "red"  || _w == "orange" || _w == "weak" || _w == "easy") _sp_ver = 1;
					if (string_length(_w) == 2 && string_char_at(_w, 1) == "v" && string_digits(_w) != "") _sp_ver = tw_num(string_digits(_w), 1);
					// the name is the first word that is not a number and not one of the words above
					if (_sp_name == _w && (_w == "blue" || _w == "strong" || _w == "hard" || _w == "big" || _w == "red" || _w == "orange" || _w == "weak" || _w == "easy"
					||  (string_length(_w) == 2 && string_char_at(_w, 1) == "v" && string_digits(_w) != "")))
					{
						_sp_name = "";
						for (var _pw2 = 0; _pw2 < array_length(_sp_words); _pw2++)
						{
							var _w2 = tw_trim(_sp_words[_pw2]);
							if (_w2 == "" || _w2 == _w || string_digits(_w2) == _w2) continue;
							if (_w2 == "blue" || _w2 == "strong" || _w2 == "hard" || _w2 == "big" || _w2 == "red" || _w2 == "orange" || _w2 == "weak" || _w2 == "easy") continue;
							if (string_length(_w2) == 2 && string_char_at(_w2, 1) == "v" && string_digits(_w2) != "") continue;
							_sp_name = _w2; break;
						}
					}
				}
				var _sp_rand = (_sp_name == "random" || _sp_name == "any" || _sp_name == "rng");
				var _row = _sp_rand ? tw_spawn_table_random() : tw_spawn_row(string_lower(_sp_name));
				if (is_undefined(_row))
				{
					global.tw_toast       = _who_s + " -> " + tw_pick_main(["unknown enemy. type !spawn random", "never heard of it. see !help mobs"]);
					global.tw_toast_timer = 300;
					global.tw_apply_refused = true;
					break;
				}
				var _obj  = _row[0];
				var _vers = tw_spawn_vers(_obj);
				var _nver = array_length(_vers);
				var _vnum = 1; // 1st, 2nd... of the versions the data has
				if (_sp_rand)            _vnum = 1 + irandom(max(0, _nver - 1));
				else if (_sp_ver >= 99)  _vnum = _nver;
				else if (_sp_ver >= 1)   _vnum = clamp(floor(_sp_ver), 1, _nver);
				var _ver  = _vers[_vnum - 1];
				var _face = (global.pc.xScale < 0) ? -1 : 1;
				for (var _sc = 0; _sc < _sp_cnt; _sc++)
				{
					var _sid = GameObject_create(global.pc.xl + (24 + 16 * _sc) * _face, global.pc.yt, _obj, _ver);
					if (_sid != noone && instance_exists(_sid)) _sid.tw_spawned = true;
				}
				if (_sp_rand) _sp_name = _row[2];
				if (_nver > 1) _sp_name += " v" + string(_vnum);
				// MOD: brief i-frames so mobs spawned on top of the PC can't hit him before he reacts.
				// NOT frames -- this field only decrements when timer_b wraps (~21 frames, see
				// update_game_timers:18), so 48 was ~16 SECONDS of invulnerability, which is what
				// made !spawn read as a free pass on stream. A real hit grants 4 (~1.4s,
				// PC_take_damage:85); match that.
				global.pc.iframes_timer = max(global.pc.iframes_timer, 4);

				global.tw_toast       = tw_pick_main([_who_s + " -> spawn " + string(_sp_cnt) + " " + (_sp_name == "" ? "daira" : _sp_name), _who_s + " -> spawn " + string(_sp_cnt) + " " + (_sp_name == "" ? "daira" : _sp_name) + ". have fun!"]);
				global.tw_toast_timer = 180;
			}
			break;

		case "swarm":
			// spawn a small pack of RANDOM enemies spread around the PC. count via tw_num
			// (default 3), CAPPED at 6 so chat can't flood the room. Each spawn rolls a
			// random type from a land-safe pool (was: all Myu).
			// Lane 09-11 (1:41:44): on the overworld / mid-cutscene the swarm is QUEUED and
			// lands on the next live battle screen (twitch_tick drains global.tw_swarm_queue).
			if (!tw_spawn_window_ok(_v, _who_s))
			{
				if (!variable_global_exists("tw_swarm_queue")) global.tw_swarm_queue = [];
				if (array_length(global.tw_swarm_queue) < 3)
				{
					array_push(global.tw_swarm_queue, { n : floor(tw_num(_arg, 3)), who : _who_s });
					global.tw_toast       = _who_s + " -> " + tw_pick_main(["swarm QUEUED for the next battle screen", "swarm QUEUED. it can wait."]);
					global.tw_toast_timer = 240;
					// queued = accepted, so it is paid for now. tw_spawn_window_ok() marked it
					// refused, and the drain in twitch_tick calls the dispatcher with no billing:
					// every swarm typed off a battle screen used to be free. (What was paid is
					// noted on the queue entry by twitch_irc_handle_line, and handed back by
					// tw_effects_clear_all if a death or a file load empties the queue first.)
					global.tw_apply_refused = false;
					global.tw_apply_queued  = true; // nothing has touched Link yet: no kill credit until it lands
				}
				break;
			}
			if (instance_exists(global.pc))
			{
				// 10-09 VOD 2:21: mods skip the cooldown, so five swarms landed in under a minute
				// ("you might crash the game with all the sprites"). Cap on what is ALREADY on screen:
				// at or above tw_swarm_cap live enemies the swarm is refused (no charge), below it the
				// pack is trimmed to fit. swarm_cap= in twitch_config.txt, default 14.
				var _live = instance_number(Enemy);
				var _cap  = variable_global_exists("tw_swarm_cap") ? global.tw_swarm_cap : 14;
				if (_live >= _cap)
				{
					global.tw_toast         = _who_s + tw_pick_main([" -> swarm refused: " + string(_live) + " mobs on screen already", " -> swarm: no. " + string(_live) + " is plenty."]);
					global.tw_toast_timer   = 180;
					global.tw_apply_refused = true;
					break;
				}
				var _n = floor(tw_num(_arg, 3));
				if (_n < 1) _n = 3;
				if (_n > 6) _n = 6;
				if (_n > _cap - _live) _n = _cap - _live;
				// land-safe mix (skip Zora, which wants shoreline). all exist w/ ver-1 data.
				var _pool = [DairA, MoblA, GoriA, StalA, Myu_A, Ache01, Atta01];
				for (var _si = 0; _si < _n; _si++)
				{
					// alternate L/R of the PC, widening slightly each step
					var _ox   = (((_si & 1) == 0) ? -1 : 1) * (16 + 8 * _si);
					var _sobj = _pool[irandom(array_length(_pool) - 1)];
					var _sid  = GameObject_create(global.pc.xl + _ox, global.pc.yt, _sobj, 1);
					if (_sid != noone && instance_exists(_sid)) _sid.tw_spawned = true; // announcer: part of a chat pack
				}
				// announcer pack (10-14): wipe the whole pack in this room without a hit -> EXCELLENT (tw_swarm_tick)
				global.tw_swarm_armed = true; global.tw_swarm_room = room; global.tw_swarm_hit = false;
				// MOD: brief i-frames so the pack can't gang-hit the PC the instant it spawns on him.
				// Same timer_b units as the spawn case above -- 4 ticks ~= 1.4s, not 48 (~16s).
				global.pc.iframes_timer = max(global.pc.iframes_timer, 4);
				global.tw_toast       = tw_pick_main([_who_s + " -> swarm " + string(_n), _who_s + " -> swarm " + string(_n) + ". this is fine.", _who_s + " -> swarm " + string(_n) + ". chat says hi."]);
				global.tw_toast_timer = 180;
			}
			break;

		// ---- crowd-control verbs: operate DIRECTLY on the live Enemy instances ---------
		// `Enemy` is the GOB parent of every fightable mob (DairA/MoblA/Myu_A/... all have
		// parentObjectId=Enemy), so with(Enemy) walks them all. Boss descends from Enemy
		// too, so every verb here EXCLUDES bosses (is_ancestor(object_index,Boss)) to keep
		// bespoke boss HP/cutscene state safe and the whole thing contained.
		case "freeze":
		case "stun":
			// HELP/FUN: freeze every on-screen NON-BOSS enemy in place for the duration.
			// Enemy AI short-circuits on a nonzero stun_timer (e.g. Daira_update:
			// "if (stun_timer) { GOB_update_2(); exit; }"), and update_EF11 ticks stun_timer
			// down 1/frame -- so we just re-assert a high value each tick (reapply; this also
			// catches enemies spawned mid-freeze) and clear it to 0 on restore. Pure stun:
			// deals NO damage, fully reversible.
			var _frozen = 0;
			with (Enemy)
			{   if (state == state_NORMAL && !is_ancestor(object_index, Boss)) { stun_timer = 30; _frozen++; }  }
			// owner ask (FEATURE_REQUESTS 09-11): "chatter FROZE 5 ENEMIES", not "chatter -> freeze"
			global.tw_toast       = (_frozen == 0) ? (_who_s + " -> FROZE NOTHING. WELL DONE.") : (_who_s + " -> FROZE " + string(_frozen) + (_frozen == 1 ? " ENEMY" : " ENEMIES") + " " + string(round(_frames / 60)) + "s");
			global.tw_toast_timer = 240;
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() {
					with (Enemy)
					{   if (state == state_NORMAL && !is_ancestor(object_index, Boss)) stun_timer = 30;  }
				},
				restore : function() {
					with (Enemy)
					{   if (!is_ancestor(object_index, Boss)) stun_timer = 0;  }
				}
			});
			break;

		case "catslap":
			// TANGIA TIE-IN (Lane 09-25 3:54: "you do cat slap and it's punching Link around").
			// Three slaps from alternating sides, no damage: each one is exactly what a real
			// enemy hit does to Link minus the HP loss (stun + pushback_pc). "!catslap N" or a
			// drop-file dur delays the first slap N frames so it can land with an overlay
			// animation (Gainey: "cat slap maybe move link if it hits time?"). Battle screens
			// only, never inside a cutscene / tally (same guard as the hostile spawns).
			if (!tw_spawn_window_ok(_v, _who_s)) break;
			if (instance_exists(global.pc))
			{
				var _cs_delay = clamp(floor(tw_num(_arg, 0)), 0, 300);
				if (_cs_delay <= 0) _cs_delay = clamp(floor(tw_num(_dur, 0)), 0, 300);
				array_push(global.tw_active, {
					frames  : _cs_delay + 3 * 26 + 2,
					wait    : _cs_delay,
					slaps   : 0,
					reapply : function() {
						if (self.wait > 0) { self.wait--; return; }
						self.wait = 26;
						if (self.slaps >= 3 || !instance_exists(global.pc) || global.pc.is_dead) return;
						if (instance_exists(g) && (g.gui_state != g.gui_state_NONE || g.cutscene)) return;
						var _side = (self.slaps mod 2 == 0) ? 1 : -1;   // right hand, left hand, right hand
						self.slaps++;
						with (global.pc)
						{
							attack_phase = 0;
							stun_timer   = Stun_DURATION1;
						}
						pushback_pc(global.pc.x + _side, $D);
					}
				});
				global.tw_toast       = _who_s + " -> " + tw_pick_main(["CAT SLAP!", "CAT SLAP! no one knows why"]);
				global.tw_toast_timer = 180;
			}
			break;

		case "flashbang":
			// TANGIA TIE-IN (Lane 09-25 3:54:58: "flashbang would be like smite"). One white
			// flash that fades out (a single flash, never a strobe), and every on-screen
			// non-boss enemy takes the smite hit. The flash is draw-time only
			// (global.tw_flash_timer, Surface_Draw_GUI_End), counted down in twitch_tick.
			global.tw_flash_timer = global.tw_flash_len;
			if (instance_exists(global.pc) && instance_exists(g))
			{
				with (Enemy)
				{
					if (state == state_NORMAL && hp > 0 && !is_ancestor(object_index, Boss))
					{   damage_gob(id, 9999, 1);  }
				}
			}
			global.tw_toast       = _who_s + " -> " + tw_pick_main(["FLASHBANG!", "FLASHBANG! MY EYES.", "FLASHBANG! think fast."]);
			global.tw_toast_timer = 180;
			break;

		case "smite":
		case "clearscreen":
			// HELP: clear the screen -- deal lethal damage to every on-screen NON-BOSS enemy
			// ONCE, through the existing damage_gob() lever (it handles death, kill count,
			// drops, SFX and the explode state for us). argument2=1 marks it a projectile hit
			// so it won't shove the PC around. Instant -> no tw_active entry needed. Guards on
			// global.pc + g because damage_gob() reads both.
			if (instance_exists(global.pc) && instance_exists(g))
			{
				with (Enemy)
				{
					if (state == state_NORMAL && hp > 0 && !is_ancestor(object_index, Boss))
					{   damage_gob(id, 9999, 1);  }
				}
			}
			break;

		case "curse":
			// FUN: a mild, NON-LETHAL HP drain-over-time for the duration. Ticks one HP off
			// roughly once a second via adjust_stat (which clamps to [0,max]), but ONLY while
			// f.hp > 1 -- so it can sap the player but can NEVER kill. No restore: the lost HP
			// is the cost (just like the instant `hurt` verb), and stays in normal bounds.
			if (instance_exists(f))
			{
				array_push(global.tw_active, {
					frames  : _frames,
					tick    : 60,
					reapply : function() {
						self.tick--;
						if (self.tick <= 0)
						{
							self.tick = 60;
							if (instance_exists(f) && f.hp > 1) adjust_stat(-1, 0);
						}
					}
				});
			}
			break;

		case "party":
			// FUN: pure-flair combo -- the disco HSV overlay AND the horizontal screen flip
			// together for the duration. Both are draw-time-ONLY flags (Surface_Draw_End),
			// touch no game/palette state, and are re-asserted each tick + cleared on restore,
			// exactly like the standalone `disco`/`flip` verbs (so nesting is safe).
			global.tw_disco = true;
			global.tw_flip  = true;
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() { global.tw_disco = true;  global.tw_flip = true;  },
				restore : function() { global.tw_disco = false; global.tw_flip = false; }
			});
			break;

		case "refill":
		case "fairy":
		case "fary":
			// HELP: top off BOTH meters at once -- full HP + full MP. adjust_stat clamps each
			// stat to its own get_stat_max(), so a huge positive delta just pins them full.
			// !fairy: StreamElements advertises it, but no case existed (dead advertised
			// command) -- a fairy that heals you is the natural reading, and VS mode
			// already blocks it in the deny list above.
			if (instance_exists(f)) adjust_stat(9999, 9999);
			global.tw_toast       = _who_s + " -> " + _v + ((_amt > 0) ? ": full life + magic" + tw_pick([" (the number does nothing)", " (cute number)"]) : tw_pick_main([": full life + magic", ": all life + magic. spoiled."]));
			global.tw_toast_timer = 180;
			break;

		case "arise":
		case "chicken":
		case "cucco": case "cuco": // Codex 12-16: priced + in the no-mercy list, never dispatched
			// FUN: turn Link into a CUCCO (chicken) for the duration. The cucco form is
			// driven entirely by (g.mod_PC_CUCCO_1 && g.spells_active & SPL_FARY) -- and
			// PC_update_1 recomputes global.pc.is_cucco from those every frame -- so we
			// just raise the FAIRY spell bit (the game's own transform lever) and clear it
			// on revert. Re-assert each tick so a room change / spell clear can't drop the
			// form early. Gated on mod_PC_CUCCO_1 (default ON); if that mod is off, casting
			// FAIRY makes a normal fairy instead, so we no-op rather than mis-transform.
			// Re-assert each tick so a room change / spell clear can't drop the
			// form early. Gated on mod_PC_CUCCO_1 (default ON); if that mod is off,
			// casting FAIRY makes a normal fairy instead, so we no-op RATHER THAN
			// MIS-TRANSFORM -- but say so (B34: this used to be silent and read as
			// a dead command on stream).
			if (instance_exists(g) && instance_exists(global.pc) && g.mod_PC_CUCCO_1
			&&  global.pc.is_cucco)
			{
				// Already a chicken: the owner's 09-11 ruling (chat 2:31:18 "allow the spell
				// version to force change form, whatever it is, to link or chicken") --
				// a second !arise un-morphs instead of re-arming the same form. Same code
				// as !link below.
				tw_force_link_form();
				global.tw_toast       = _who_s + " -> arise (LINK again)";
				global.tw_toast_timer = 180;
				break;
			}
			if (instance_exists(g) && instance_exists(global.pc) && g.mod_PC_CUCCO_1)
			{
				var _had_fary = (g.spells_active & SPL_FARY) != 0;
				// Lane 09-25 (1:25:40): "I can't downstab with the twitch chicken. So I'm just
				// useless." A player who has EARNED tier 2 (CuccoSpell2_Acquired, option on)
				// gets the tier-2 bird from the real spell -- CuccoSpell2_Active is what lets
				// a chicken's downward stab land (GOB_body_collide_pc_sword). The chat bird
				// only raised FAIRY, i.e. a tier-1 downgrade. Match what they earned.
				var _t2 = (g.CuccoSpell2_Acquired && g.CuccoSpell2_Option);
				g.spells_active |= SPL_FARY;
				if (_t2) g.CuccoSpell2_Active = 1;
				array_push(global.tw_active, {
					frames   : _frames,
					had_fary : _had_fary,
					t2       : _t2,
					reapply  : function() {
						if (!instance_exists(g)) return;
						g.spells_active |= SPL_FARY;
						if (self.t2) g.CuccoSpell2_Active = 1;
					},
					// only clear the bit if the player wasn't already fairy/cucco before us,
					// so we never strip a form the player set themselves.
					restore  : function() {
						if (!instance_exists(g) || self.had_fary) return;
						tw_cucco_unmorph();
						if (self.t2) g.CuccoSpell2_Active = 0; // back to the Link state a real cast leaves
					}
				});
				global.tw_toast       = _who_s + " -> " + tw_pick_main(["arise (CHICKEN!)", "arise chicken. chicken arise.", "arise (CHICKEN!). bawk."]);
				global.tw_toast_timer = 180;
			}
			else
			{
				// Lane could not parse the old text (09-11 1:42:54 "Needs the mod enabled in
				// save settings? What does that mean?" ... "Twitch mod?"). Name the thing.
				global.tw_toast       = _who_s + " -> arise: cucco is off for this save";
				global.tw_toast_timer = 300;
				global.tw_apply_refused = true; // no charge for a no-op
			}
			break;

		case "link":
		case "unchicken":
			// Force Link form back (Lane 09-11 2:30:53 "exclamation point be link again").
			// Helpful verb: ends any chat-cast cucco early; never touches a form the
			// player set themselves (only OUR fairy bit is cleared, see the helper).
			if (instance_exists(global.pc) && global.pc.is_cucco)
			{
				tw_force_link_form();
				global.tw_toast       = _who_s + " -> " + tw_pick_main(["LINK again", "LINK again. the chicken had a good run."]);
			}
			else
			{
				global.tw_toast       = _who_s + " -> " + tw_pick_main(["already Link", "already Link. sadly."]);
			}
			global.tw_toast_timer = 180;
			break;

		case "ice":
		case "icefloor":
			// FUN (ported from the Z3 mod's !ice): the floor is ice for the duration --
			// ground friction drops to 1/4 (PC_update_horizontal applies its -1/frame
			// decel only every 4th frame while the flag is set), so momentum carries
			// and you keep sliding after releasing the d-pad. Pure flag, fully
			// reversible, nothing persistent.
			global.tw_ice = true;
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() { global.tw_ice = true;  },
				restore : function() { global.tw_ice = false; }
			});
			break;

		case "moon":
			// FUN: quarter gravity for the duration -- big floaty jumps. Zelda 2 is a
			// PLATFORMER, so the gravity verb the Z3 (ALTTP) brainstorm dropped for
			// having nothing to push against lands perfectly here. PC_update_vertical
			// folds the flag into _grav_add -- the same accumulator the OG variable
			// jump (jump-held = lighter gravity) already uses, so the feel is native.
			global.tw_moon = true;
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() { global.tw_moon = true;  },
				restore : function() { global.tw_moon = false; }
			});
			break;

		case "root":
			// HOSTILE (Z3-family port): immobilize -- can't walk or jump, but CAN still
			// attack. Flailing at enemies you can't reach is the joke. Uses the game's
			// own pc_lock bits (PC_LOCK_HSPD is the exact bit elevators/cutscenes use),
			// so it is reversible and cannot corrupt state. Re-assert each tick (some
			// systems ASSIGN pc_lock, e.g. the Ganon fight); restore clears only OUR
			// bits so it never un-locks a cutscene mid-hold.
			// Duration: Lane, 09-11 stream 1:44:31 / 1:45:01 -- "make root like max 10
			// seconds ... fix the root to be random 7 to 12 seconds"; the global 5-45s RNG
			// gave him a 20s root at 0:33 ("might as well just be !kill"). Explicit
			// "!root N" still wins.
			if (_arg_frames <= 0) _frames = 420 + irandom(300); // 7..12 s
			if (instance_exists(g))
			{
				g.pc_lock |= (PC_LOCK_HSPD | PC_LOCK_JUMP);
				array_push(global.tw_active, {
					frames  : _frames,
					bits    : (PC_LOCK_HSPD | PC_LOCK_JUMP),
					reapply : function() { if (instance_exists(g)) g.pc_lock |= self.bits;  },
					restore : function() { if (instance_exists(g)) g.pc_lock &= ~self.bits; }
				});
			}
			break;

		case "toasty": // 11-20 VOD: zero Toastys all stream at 1 in 10 (Lane 1:54, 2:06, 2:23); asm0deus typed "!toasty",
			// owner "i was hoping for it to toasty rng". A paid, guaranteed one: the FLAWLESS splash with Toasty forced.
			if (variable_global_exists("tw_toasty_1in") && global.tw_toasty_1in <= 0)
			{
				global.tw_toast       = _who_s + " -> " + tw_pick_main(["Toasty is switched off (TOASTY row)", "toasty is off. he is resting."]);
				global.tw_toast_timer = 240;
				global.tw_apply_refused = true;
				break;
			}
			tw_toasty_pop(); // 12-17 owner: on its own, no FLAWLESS line
			global.tw_toast       = _who_s + " -> " + tw_pick_main(["TOASTY!", "TOASTY! AS ORDERED."]);
			global.tw_toast_timer = 120;
			break;

		case "fatality":
		case "friendship":
		case "flawless":
		case "finisher":
		case "babality": // 10-14: the jingle + baby Link, see tw_babality
			// FUN: fire the MK2 splash on demand (no gameplay effect). "finisher" = random.
			tw_flawless_event((_v == "finisher") ? "" : _v);
			global.tw_toast       = _who_s + " -> " + string_upper(_v);
			global.tw_toast_timer = 120;
			break;

		case "np":
		case "nowplaying":
		case "track":
		case "song": case "z2song": // Codex 12-16: the documented spelling
			// Helpful, no effect: answer chat's perennial "what song is this" with the current
			// track (tracked by tw_nowplaying_set from aud_play_sound). Free of the cooldown
			// in spirit, but it still passes the global gate like everything else.
			if (variable_global_exists("tw_np_name") && string(global.tw_np_name) != "")
			{
				global.tw_toast       = "NOW PLAYING: " + string(global.tw_np_name);
				global.tw_np_timer    = 300;
			}
			else
			{
				global.tw_toast       = _who_s + " -> " + tw_pick_main(["nothing playing", "enjoy the silence."]);
			}
			global.tw_toast_timer = 240;
			break;

		// ---- round 10c: combos, jokes, help, challenge, disorient -------------------
		// meth = moon + jump + speed (asm0deus 09-11 1:07:44 "!suggestion !meth").
		case "meth":
			twitch_apply("moon",  "", _who_s, _dur);
			twitch_apply("jump",  "", _who_s, _dur);
			twitch_apply("speed", "", _who_s, _dur);
			global.tw_toast       = _who_s + " -> METH: moon + jump + speed. do not sleep.";
			global.tw_toast_timer = 240;
			break;

		// quantumentangle (Lane/SivUO "add that"): a joke with a tiny random side effect.
		case "quantumentangle":
			{
				var _qe = choose("shake", "disco", "moon", "shrink", "grow");
				// 11-20 VOD 1:27 (Lane: "!qe 60" -> "it lasted like seconds"): the seconds now count, 3 s without one
				twitch_apply(_qe, string((_arg_secs > 0) ? clamp(_arg_secs, 1, 60) : 3), _who_s, "");
				global.tw_toast       = tw_pick_main([_who_s + " -> quantum: " + _qe + " here. elsewhere: unknown", _who_s + " -> quantum: " + _qe + ". dont look."]);
				global.tw_toast_timer = 240;
			}
			break;

		// help: the one-screen "how chat plays" card (tw_help_draw). MrMaseTV 09-11.
		case "help":
		{
			// "!help hurt" pages the card by category (09-30 review); bare !help = the full list
			var _hc = tw_help_cat_canon(_arg);
			if (string(_arg) != "" && _hc == "")
			{
				global.tw_toast       = "!help hurt chaos mobs fun rl mods";
				global.tw_toast_timer = 300;
				break;
			}
			// 10-24 VOD 0:55:51, Lane: "that whole thing that blocked my screen right then, that was
			// from chat, that's the biggest troll" (asm0deus typed !commands). The card is now behind
			// the HELP CARD row (CHAT EXTRAS, off by default); off = a one-line toast pointing at the
			// pinned list instead of 8 s of full-screen text.
			if (!variable_global_exists("tw_help_card") || !global.tw_help_card)
			{
				global.tw_toast       = _who_s + " -> commands: pinned list, or !help verb";
				global.tw_toast_timer = 240;
				global.tw_apply_refused = true; // nothing drawn, nothing charged
				break;
			}
			tw_help_show(_hc);
			global.tw_toast       = _who_s + " -> help" + (_hc != "" ? " " + _hc : "") + " on screen";
			global.tw_toast_timer = 120;
			break;
		}

		// challenge: Lane's design (09-11 2:53): flip stays on for the WHOLE palace, life
		// capped at 4 containers, no reprieve (helpful verbs blocked). Ends when he leaves
		// the palace (twitch_tick clears it); it SURVIVES a death (keep_on_death -- the old
		// DeathScreen_Step clear fought that flag and won). Only in a palace.
		case "challenge":
			if (variable_global_exists("tw_challenge_on") && !global.tw_challenge_on)
			{   // NO MERCY row off (Lane 11-06: with infinite lives a challenge never ends on its own)
				global.tw_toast       = _who_s + " -> challenge is turned off by the streamer";
				global.tw_toast_timer = 240;
				global.tw_apply_refused = true;
				break;
			}
			if (!instance_exists(g) || g.dungeon_num <= 0)
			{
				global.tw_toast       = _who_s + " -> challenge needs a palace";
				global.tw_toast_timer = 240;
				global.tw_apply_refused = true;
				break;
			}
			if (variable_global_exists("tw_challenge") && global.tw_challenge)
			{
				global.tw_toast       = _who_s + " -> " + tw_pick_main(["challenge is already on", "challenge is already on. greedy."]);
				global.tw_toast_timer = 180;
				global.tw_apply_refused = true;
				break;
			}
			global.tw_challenge = true;
			global.tw_flip      = true;
			array_push(global.tw_active, {
				frames        : 999999,
				keep_on_death : true, // V9-4: the challenge lasts the palace, not one life
				reapply : function() {
					if (!global.tw_challenge) { self.frames = 0; return; }
					global.tw_flip = true;
					if (instance_exists(f) && f.hp > 4 * Container_AMT) f.hp = 4 * Container_AMT;
				},
				restore : function() { global.tw_challenge = false; global.tw_flip = false; }
			});
			global.tw_toast       = _who_s + " -> " + tw_pick_main(["CHALLENGE: 4 hearts, flipped, no help", "CHALLENGE! 4 hearts, flipped. suffer."]);
			global.tw_toast_timer = 300;
			break;

		// disorient: confuse that also swaps UP and DOWN (Lane 09-11 3:47:45 "confuse
		// doesn't do up and down"; owner's call was to keep !confuse as is and add this).
		case "disorient":
			if (_arg_frames > 0)           _frames = _arg_frames;
			else if (tw_num(_dur, 0) <= 0) _frames = 600 + irandom(1200);
			global.tw_confuse   = true;
			global.tw_confuse_v = true;
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() { global.tw_confuse = true;  global.tw_confuse_v = true;  },
				restore : function() { global.tw_confuse = false; global.tw_confuse_v = false; }
			});
			global.tw_toast       = tw_pick_main([_who_s + " -> DISORIENT " + string(round(_frames / 60)) + "s: every direction swapped", _who_s + " -> DISORIENT " + string(round(_frames / 60)) + "s. up is down."]);
			global.tw_toast_timer = 240;
			break;

		// stasis: freeze LINK in place, mid-air included (Lane 09-11 1:41:18, 1:43:51, and his
		// key-4 note "make it freeze link"). 3 s default, "!stasis N" up to 10 s. Root's lock
		// bits stop walking/jumping, PC_update_vertical skips gravity, reapply pins x/y.
		case "stasis":
			{
				var _st_secs = clamp(tw_num(_arg, 3), 1, 10);
				_frames = floor(_st_secs * 60);
				if (instance_exists(g) && instance_exists(global.pc))
				{
					global.tw_stasis = true;
					g.pc_lock |= (PC_LOCK_HSPD | PC_LOCK_JUMP);
					array_push(global.tw_active, {
						frames  : _frames,
						pc_id   : global.pc,
						sxl     : global.pc.xl,
						syt     : global.pc.yt,
						bits    : (PC_LOCK_HSPD | PC_LOCK_JUMP),
						reapply : function() {
							// a death, a respawn or a room change ends the hold: never pin a new Link to old coordinates
							if (!instance_exists(global.pc) || global.pc != self.pc_id || (instance_exists(g) && g.ChangeRoom_timer > 0))
							{   self.frames = 0; return;  }
							global.tw_stasis = true;
							if (instance_exists(g)) g.pc_lock |= self.bits;
							set_xlyt(global.pc, self.sxl, self.syt); // keeps xl/yt/xc/yb and the hit boxes in step with x/y
							global.pc.vspd = 0; global.pc.hspd = 0;
						},
						restore : function() { global.tw_stasis = false; if (instance_exists(g)) g.pc_lock &= ~self.bits; }
					});
					global.tw_toast       = tw_pick_main([_who_s + " -> STASIS " + string(_st_secs) + "s. hang in there.", _who_s + " -> STASIS " + string(_st_secs) + "s. enjoy the view"]);
					global.tw_toast_timer = 240;
				}
			}
			break;

		// reshuffle (Lane's "enemy reshuffler", 09-11 / 09-12): re-roll the seed's enemy randomizer
		// mid-run. Items, spells, palaces, towns untouched; the next screen uses the new roll.
		case "reshuffle":
			{
				var _rs = Rando_reshuffle_enemies();
				if (_rs == "")
				{
					global.tw_toast       = _who_s + " -> " + tw_pick_main(["ENEMIES RESHUFFLED. the next screen is a surprise.", "new enemies, who dis."]);
					global.tw_toast_timer = 300;
				}
				else
				{
					global.tw_toast       = _who_s + " -> reshuffle: " + _rs;
					global.tw_toast_timer = 240;
					global.tw_apply_refused = true;
				}
			}
			break;

		// ---- ROCKET LEAGUE quick chat (round 11) -----------------------------------
		// Twelve plates, zero game effect -- the whole point is that chat can be obnoxious
		// on purpose. They push straight to tw_toast_push and zero tw_toast_timer instead of
		// going through global.tw_toast, because the generic "who -> verb" feedback set above
		// would be adopted by tw_toast_legacy_poll and draw a SECOND plate behind this one.
		// The gag ships with the feature: three of the same line inside 6 s and the game does
		// what Rocket League does -- "CHAT DISABLED FOR 4 SECONDS", and it means it.
		case "niceshot": case "whatasave": case "calculated": case "savage":
		case "closeone": case "okay":      case "faking":     case "gg":
		case "ez":       case "wow":       case "noproblem":  case "thanks":
		case "mybad": case "sorry": case "omg": case "holycow": case "sick": case "needboost": case "igotit": case "taketheshot": case "thisisrl": // 12-25
			{
				global.tw_toast_timer = 0;
				if (!variable_global_exists("tw_rl") || !global.tw_rl)
				{
					global.tw_toast         = _who_s + " -> " + tw_pick_main(["rocket league is off (twitch options)", "rocket league is off. this is zelda."]);
					global.tw_toast_timer   = 240;
					global.tw_apply_refused = true;
					break;
				}
				var _rl_txt = "";
				switch (_v)
				{
					case "niceshot":   _rl_txt = "NICE SHOT!";   break;
					case "whatasave":  _rl_txt = "WHAT A SAVE!"; break;
					case "calculated": _rl_txt = "CALCULATED.";  break;
					case "savage":     _rl_txt = "SAVAGE!";      break;
					case "closeone":   _rl_txt = "CLOSE ONE!";   break;
					case "okay":       _rl_txt = "OKAY.";        break;
					case "faking":     _rl_txt = "FAKING.";      break;
					case "gg":         _rl_txt = "GG";           break;
					case "ez":         _rl_txt = "EZ";           break;
					case "wow":        _rl_txt = "WOW!";         break;
					case "noproblem":  _rl_txt = "NO PROBLEM.";  break;
					case "mybad":         _rl_txt = "MY BAD..."; break;
					case "sorry":         _rl_txt = "SORRY!"; break;
					case "omg":           _rl_txt = "OMG!"; break;
					case "holycow":       _rl_txt = "HOLY COW!"; break;
					case "sick":          _rl_txt = "SIIIICK!"; break;
					case "needboost":     _rl_txt = "NEED BOOST!"; break;
					case "igotit":        _rl_txt = "I GOT IT!"; break;
					case "taketheshot":   _rl_txt = "TAKE THE SHOT!"; break;
					case "thisisrl":      _rl_txt = "THIS IS ROCKET LEAGUE!"; break;
					default:           _rl_txt = "THANKS!";      break; // thanks
				}
				// muted: silently eaten, and refused so the points economy charges nobody
				// for a command that did nothing.
				if (current_time < global.tw_rl_mute_until)
				{   global.tw_apply_refused = true; break;  }

				if (_rl_txt == global.tw_rl_last_text && current_time - global.tw_rl_last_t < 6000)
					global.tw_rl_last_count++;
				else
				{   global.tw_rl_last_text = _rl_txt; global.tw_rl_last_count = 1;  }
				global.tw_rl_last_t = current_time;

				if (global.tw_rl_last_count >= 3)
				{   // the third one is the one that gets you muted -- it never draws
					global.tw_rl_mute_until = current_time + 4000;
					global.tw_rl_last_text  = "";
					global.tw_rl_last_count = 0;
					tw_toast_push("CHAT DISABLED FOR 4 SECONDS", "", "warn", "chat"); // chat-caused: CHAT TOASTS setting
					break;
				}
				tw_toast_push(_rl_txt, "FROM " + _who_s, "chat");
			}
			break;

		case "version": case "ver": case "build": // all three are in tw_verb_all + tw_points_cost
			global.tw_toast       = "ZALiA " + ZALIA_VERSION + " (" + zalia_build_day() + ")";
			global.tw_toast_timer = 240;
			break;

		// ---- 09-30 review: vote, kills, top -----------------------------------------
		// vote: "!vote dark flip [secs]" -- chat picks between two effects; the winner fires
		// through this dispatcher as "CHAT" when the clock runs out (twitch_vote.gml).
		case "vote":
			if (!tw_vote_start(_arg, _who_s)) global.tw_apply_refused = true; // start() toasted why
			break;

		// kills: who has killed the runner most this session (death blame, DeathScreen_Step)
		case "kills":
		{
			var _kt = tw_kills_top(3, true);
			global.tw_toast       = (_kt == "") ? "0 kills. chat, do better." : "KILLS: " + _kt;
			global.tw_toast_timer = 300;
			break;
		}

		// top: the points leaderboard (twitch_points)
		// ---- 10-14 fun round: gambling (owner: "they gamble crazy") ----------------
		case "bet":     // !bet flawless|win|death N  while a boss is on screen (twitch_vote.gml)
			if (!tw_bet_place(_arg, _who_s)) global.tw_apply_refused = true;
			break;
		case "bounty":  // !bounty <enemy> N  -- 2x on its next kill. OFF by default (bounty=1)
			if (!tw_bounty_place(_arg, _who_s)) global.tw_apply_refused = true;
			break;

		case "top":
			if (variable_global_exists("tw_points_on") && global.tw_points_on)
			{
				var _pt = tw_points_top(2);
				global.tw_toast = (_pt == "") ? "no points yet. talk more." : "RICHEST: " + _pt;
			}
			else global.tw_toast = _who_s + " -> points are off. everyone is equally broke.";
			global.tw_toast_timer = 300;
			break;

		// ---- round 10h: points, ghost, crush ---------------------------------------
		case "points": case "pts": case "bal":
			if (variable_global_exists("tw_points_on") && global.tw_points_on)
				global.tw_toast = _who_s + " -> " + string(floor(tw_points_get(_who_s))) + " pts (1 per message, +5 every 5 min)";
			else
				global.tw_toast = _who_s + " -> points are off. everything is free.";
			global.tw_toast_timer = 240;
			break;

		// ghost (twitchvin): every non-boss enemy on screen is nearly invisible for a while
		// ---- 10-24 chat !suggest round (asm0deus), approved by the owner 10-28 --------------
		// slimed: "Rains down slimes by X intensity and for X duration, i.e. !slimed 3 60 would do
		// rank 3 rain of slimes for 60 seconds" (2:45:45). Lane (2:35:49): "like a speedrun with
		// tower defense in it ... good idea". Bots drop in from the top edge of the view at a pace
		// set by the rank; the SWARM CAP is the ceiling, and nothing drops mid-cutscene/menu.
		case "flute":
			// !FLUTE (HungSo1o 11-06 1:26:54, Lane's rules 11-09): warp Link to a RANDOM town he has already been
			// in, the other continent included once he has been there. Works without the flute item. Typed off
			// the overworld it waits until he is back on the map ("make sure it doesn't trigger until I exit
			// the screen"). One per 10 minutes for all of chat, its own clock (not !prison's). Uses the game's
			// own rando flute-warp (Overworld Warp_state): the tune, the spin, the black screen, the landing.
			if (!variable_global_exists("tw_flute_next")) global.tw_flute_next = 0;
			if (current_time < global.tw_flute_next)
			{
				var _fl_left = ceil((global.tw_flute_next - current_time) / 1000);
				global.tw_toast = _who_s + " -> flute cooldown: " + string(_fl_left div 60) + "m " + string(_fl_left mod 60) + "s left";
				global.tw_toast_timer = 240; global.tw_apply_refused = true; break;
			}
			if (variable_global_exists("tw_flute_pending") && is_struct(global.tw_flute_pending))
			{
				global.tw_toast = _who_s + " -> a flute is already on the way"; global.tw_toast_timer = 180;
				global.tw_apply_refused = true; break;
			}
			if (array_length(tw_flute_towns()) == 0)
			{
				global.tw_toast = _who_s + " -> flute: Link hasn't been in a town yet"; global.tw_toast_timer = 240;
				global.tw_apply_refused = true; break;
			}
			global.tw_flute_next    = current_time + TW_FLUTE_COOLDOWN_MS;
			global.tw_flute_pending = { who : _who_s, fresh : true, paid : 0, payer : "" };
			if (tw_flute_try_fire())
			{
				global.tw_toast = _who_s + " -> " + tw_pick_main(["FLUTE! off to ", "next stop: "]) + global.tw_flute_last_town; global.tw_toast_timer = 300;
			}
			else
			{
				global.tw_toast = _who_s + " -> flute QUEUED (overworld)"; global.tw_toast_timer = 300;
				global.tw_apply_queued = true; // nothing has touched Link yet
			}
			break;

		case "present": case "gift": case "presents":
			// XMAS (owner 12-16): a wrapped box drops in front of Link and opens into a P-bag, a magic jar, a fairy
			// or an extra life. 1 in N (present_coal_1in=, default 4) is coal: a Santa Moblin. "!present coal" forces coal.
			if (!tw_xmas())
			{
				global.tw_toast = _who_s + " -> presents: Dec 1 to Jan 6, XMAS MODE on"; global.tw_toast_timer = 240;
				global.tw_apply_refused = true; break;
			}
			if (!tw_spawn_window_ok(_v, _who_s)) break; // Codex review 12-16: no drops mid-cutscene / menu / room change
			if (!instance_exists(g) || !instance_exists(global.pc) || g.room_type != "A" || global.pc.is_dead)
			{
				global.tw_toast = _who_s + " -> presents drop on side-scroll screens only"; global.tw_toast_timer = 240;
				global.tw_apply_refused = true; break;
			}
			{
				var _pr = tw_present_drop(_who_s, _arg);
				if (string_pos("PRESENT", _pr) == 0) global.tw_apply_refused = true;
				global.tw_toast = _who_s + " -> " + _pr; global.tw_toast_timer = 240;
			}
			break;

		case "sleigh": case "santa": case "hohoho":
			// XMAS (owner 12-16): Santa's sleigh crosses the top of the screen (5 s) and drops one present in front of Link.
			if (!tw_xmas())
			{
				global.tw_toast = _who_s + " -> sleigh: Dec 1 to Jan 6, XMAS MODE on"; global.tw_toast_timer = 240;
				global.tw_apply_refused = true; break;
			}
			if (!global.tw_sleigh_on)
			{
				global.tw_toast = _who_s + " -> " + tw_pick_main(["the sleigh is parked (switched off)", "the sleigh is parked. santa is off."]); global.tw_toast_timer = 240;
				global.tw_apply_refused = true; break;
			}
			if (global.tw_sleigh_p >= 0)
			{
				global.tw_toast = _who_s + " -> " + tw_pick_main(["the sleigh is already overhead", "the sleigh is already up. one santa."]); global.tw_toast_timer = 180;
				global.tw_apply_refused = true; break;
			}
			if (global.tw_sleigh_cd > 0)
			{
				global.tw_toast = _who_s + " -> Santa is busy, " + string(ceil(global.tw_sleigh_cd / 60)) + tw_pick_main([" s", " s. cookie break."]); global.tw_toast_timer = 180;
				global.tw_apply_refused = true; break;
			}
			tw_sleigh_start(true, true);
			global.tw_sleigh_cd = 60 * 60;
			global.tw_toast = _who_s + " -> " + tw_pick_main(["HO HO HO! Santa's sleigh is passing", "HO HO HO! look up.", "HO HO HO! do not shoot the sleigh."]); global.tw_toast_timer = 240;
			break;

		case "boulder":
			// !BOULDER [1-5] (owner 11-06 1:12:24 + Lane 1:11:49, Lane's rules 11-09): a wall of the game's own
			// hammer boulders right in front of Link on the overworld ("a viewer makes me step out of the way
			// into enemies"). Dropped even without the hammer. They stay until he leaves the overworld (an
			// encounter, a town, a cave), then every one is put back. The hammer breaks them like any boulder
			// and leaves the ground that was there. Default 3 (a wall), 1 = a single rock.
			if (!instance_exists(g) || g.room_type != "C" || !variable_global_exists("OVERWORLD") || !instance_exists(global.OVERWORLD))
			{
				global.tw_toast = _who_s + " -> boulders only drop on the overworld"; global.tw_toast_timer = 240;
				global.tw_apply_refused = true; break;
			}
			if (!variable_global_exists("tw_boulders")) global.tw_boulders = [];
			if (array_length(global.tw_boulders) >= TW_BOULDER_MAX)
			{
				global.tw_toast = _who_s + tw_pick_main([" -> boulder refused: " + string(TW_BOULDER_MAX) + " on the map already", " -> no rock. " + string(TW_BOULDER_MAX) + " is a quarry."]); global.tw_toast_timer = 240;
				global.tw_apply_refused = true; break;
			}
			{
				var _bo_n = clamp(floor(tw_num(_arg, 3)), 1, 5);
				var _bo_made = tw_boulder_drop(_bo_n);
				if (_bo_made < 0)
				{   // Link is mid-step: drop it the moment he stops (a frame or two)
					global.tw_boulder_pending = { n : _bo_n, who : _who_s };
					global.tw_toast = _who_s + " -> BOULDER! incoming"; global.tw_toast_timer = 240;
				}
				else if (_bo_made == 0)
				{
					global.tw_toast = _who_s + ((variable_global_exists("tw_boulder_sealed") && global.tw_boulder_sealed)
					                ? " -> no boulder: it would seal Link in (no hammer)" : " -> no room for a boulder in front of Link"); global.tw_toast_timer = 240;
					global.tw_apply_refused = true;
				}
				else
				{
					global.tw_toast = _who_s + " -> BOULDER! " + tw_pick_main([((_bo_made == 1) ? "a rock" : string(_bo_made) + " rocks") + " in your way", "got a hammer?"]); global.tw_toast_timer = 240;
				}
			}
			break;

		case "prison":
			// !PRISON (Lane 11-06 1:54:13 idea, his rules on Discord 11-09): the room's exits lock and chat's
			// prison sends 3 waves of 3 random mobs, harder each wave; clear all 3 and he walks free. Not in a
			// boss room. Dying ends it (tw_effects_clear_all runs restore). Falling down a pit is the one way out
			// that stays open (a pit with no floor below would otherwise hold him off screen), and leaving the
			// room that way ends it too. One prison per 10 minutes for ALL of chat, so a seed can't be
			// stun-locked (owner 11-09: chat-wide). The exits are held shut by tw_prison_blocks_exit in
			// PC_update_1c; nothing here changes an Exit's own open flag, so nothing needs putting back.
			if (!tw_spawn_window_ok(_v, _who_s)) break;
			if (instance_exists(Boss))
			{
				global.tw_toast = _who_s + " -> no prison in a boss room"; global.tw_toast_timer = 240;
				global.tw_apply_refused = true; break;
			}
			if (variable_global_exists("tw_prison_on") && global.tw_prison_on)
			{
				global.tw_toast = _who_s + " -> " + tw_pick_main(["already in prison", "already doing time."]); global.tw_toast_timer = 180;
				global.tw_apply_refused = true; break;
			}
			if (!variable_global_exists("tw_prison_next")) global.tw_prison_next = 0;
			if (current_time < global.tw_prison_next)
			{
				var _pr_left = ceil((global.tw_prison_next - current_time) / 1000);
				global.tw_toast = _who_s + " -> prison cooldown: " + string(_pr_left div 60) + "m " + string(_pr_left mod 60) + "s left";
				global.tw_toast_timer = 240; global.tw_apply_refused = true; break;
			}
			if (!instance_exists(global.pc)) { global.tw_apply_refused = true; break; }
			global.tw_prison_next = current_time + TW_PRISON_COOLDOWN_MS;
			global.tw_prison_on   = true;
			global.tw_prison_fast = false;
			global.tw_prison      = { rm : room, wave : 0, ids : [], wave_frames : 0, gap : 60, who : _who_s };
			array_push(global.tw_active, {
				frames  : 999999,
				reapply : function() { if (!tw_prison_step()) self.frames = 0; },
				restore : function() { tw_prison_end(); }
			});
			global.tw_toast       = _who_s + " -> " + tw_pick_main(["PRISON! exits locked: clear 3 waves to get out", "PRISON! 3 waves. no bail.", "PRISON! 3 waves. do not pass go."]);
			global.tw_toast_timer = 300;
			break;

		case "ambush":
			// OVERWORLD AMBUSH (owner in chat 11-06 1:10:51: "we need a way to spawn overworld mobs and/or
			// something to fuck with Lane when he's on the overworld"; 11-08: "make it dangerous for him to
			// walk the overworld"). Every other hostile verb is battle-screen only, so the map was a safe zone.
			// Fills FREE encounter slots in Overworld.dg_enc_inst -- the same rows Overworld_enc_spawn_update
			// writes -- with blobs around Link. The game's own Overworld_enc_inst_update chases him with them
			// and starts the battle on contact, so nothing here touches movement or the fight itself. Like the
			// natural ones, a blob only pulls him into a fight on a tile that HAS an encounter scene (not on a
			// road or in a town). The life timer ticks every 21 frames (update_game_timers, timer_b).
			// !ambush [1-6] [secs] [weak|strong]: 3 blobs, 20 s, strong by default; max 6 (the grid), 60 s.
			if (!instance_exists(g) || g.room_type != "C" || !variable_global_exists("OVERWORLD") || !instance_exists(global.OVERWORLD))
			{
				global.tw_toast         = _who_s + " -> " + tw_pick_main(["ambush only works on the overworld", "no blobs indoors. overworld only."]);
				global.tw_toast_timer   = 240;
				global.tw_apply_refused = true;
				break;
			}
			{
				var _am_n = 3, _am_secs = 20, _am_k = 0, _am_type = g.ENC_STRG;
				var _am_parts = string_split(string(_arg), " ", true);
				for (var _ai = 0; _ai < array_length(_am_parts); _ai++)
				{
					var _atok = string_lower(tw_trim(_am_parts[_ai]));
					if (_atok == "weak" || _atok == "small")   { _am_type = g.ENC_WEAK; continue; }
					if (_atok == "strong" || _atok == "big")   { _am_type = g.ENC_STRG; continue; }
					if (_atok == "" || string_digits(_atok) != _atok) continue;
					if (_am_k == 0)      _am_n    = floor(tw_num(_atok, 3));
					else if (_am_k == 1) _am_secs = floor(tw_num(_atok, 20));
					_am_k++;
				}
				_am_n    = clamp(_am_n, 1, 6);
				_am_secs = clamp(_am_secs, 5, 60);
				var _am_ticks = ceil(_am_secs * 60 / 21);
				// spots around Link: 3-4 tiles out on each side, then the diagonals
				var _am_off = [[48,0], [-48,0], [0,48], [0,-48], [64,64], [-64,-64]]; // decimal: "[$" opens a struct accessor in GML
				var _am_made = 0;
				with (global.OVERWORLD)
				{
					if (flute_timer) break; // mid-flute: the encounter code is paused anyway
					var _am_px = ow_pc_xy(0), _am_py = ow_pc_xy(1);
					var _am_w  = ds_grid_width(dg_enc_inst), _am_h = ds_grid_height(dg_enc_inst);
					for (var _as = 0; _as < _am_w && _am_made < _am_n; _as++)
					{
						if (dg_enc_inst[#_as,0]) continue; // a natural blob is using this slot
						for (var _aj = 0; _aj < _am_h; _aj++) dg_enc_inst[#_as,_aj] = 0;
						var _ao = _am_off[_am_made mod array_length(_am_off)];
						dg_enc_inst[#_as,0] = _am_type;
						dg_enc_inst[#_as,1] = _am_px + _ao[0];
						dg_enc_inst[#_as,2] = _am_py + _ao[1];
						dg_enc_inst[#_as,3] = 0;
						dg_enc_inst[#_as,4] = 0;
						dg_enc_inst[#_as,ENC_INST_TMR_IDX] = _am_ticks;
						_am_made++;
					}
				}
				if (_am_made <= 0)
				{
					global.tw_toast         = _who_s + " -> no ambush: too many blobs";
					global.tw_toast_timer   = 240;
					global.tw_apply_refused = true;
					break;
				}
				// 11-20 VOD 0:22:54, Lane: "if Ambush is only in the overworld and we have Boulder, just combine
				// the two: it ambushes me AND puts boulders in front of me so it's easier for you to get me."
				// Owner in chat: "will do, combine as Lane said". Same rules as !boulder (never sealed in,
				// never on an entrance, map cap); a refused wall never refuses the ambush.
				var _am_rocks = 0;
				if (!variable_global_exists("tw_boulders")) global.tw_boulders = [];
				if (array_length(global.tw_boulders) < TW_BOULDER_MAX)
				{
					_am_rocks = tw_boulder_drop(3);
					if (_am_rocks < 0) { global.tw_boulder_pending = { n : 3, who : _who_s }; _am_rocks = 3; } // mid-step: lands when he stops
				}
				global.tw_toast       = _who_s + " -> AMBUSH! " + string(_am_made) + ((_am_type == g.ENC_WEAK) ? " small" : " big") + " blob" + ((_am_made == 1) ? "" : "s") + ((_am_rocks > 0) ? " + rocks" : "") + ", " + string(_am_secs) + "s";
				global.tw_toast_timer = 240;
			}
			break;

		case "slimed":
			if (!tw_spawn_window_ok(_v, _who_s)) break;
			{
				var _sl_rank = 1, _sl_secs = 0, _sl_n = 0;
				var _sl_parts = string_split(string(_arg), " ", true);
				for (var _si = 0; _si < array_length(_sl_parts); _si++)
				{
					var _tok = tw_trim(_sl_parts[_si]);
					if (_tok == "" || string_digits(_tok) != _tok) continue;
					if (_sl_n == 0)      _sl_rank = floor(tw_num(_tok, 1));
					else if (_sl_n == 1) _sl_secs = floor(tw_num(_tok, 0));
					_sl_n++;
				}
				_sl_rank = clamp(_sl_rank, 1, 3);
				// the generic "!verb N" parse read the RANK as seconds; the duration is the second number
				if (_sl_secs > 0) _frames = clamp(_sl_secs, 1, 60) * 60;
				else              _frames = ((variable_global_exists("tw_effect_secs") && global.tw_effect_secs > 0) ? global.tw_effect_secs : 5) * 60;
				var _sl_every = (_sl_rank >= 3) ? 25 : ((_sl_rank == 2) ? 50 : 90);
				array_push(global.tw_active, {
					frames  : _frames, every : _sl_every, tick : 0,
					reapply : function() {
						self.tick++;
						if ((self.tick mod self.every) != 0) return;
						if (!instance_exists(g) || !instance_exists(global.pc)) return;
						if (g.room_type != "A" || g.cutscene || g.gui_state != g.gui_state_NONE || g.ChangeRoom_timer > 0 || g.FallScene_timer) return;
						var _cap = variable_global_exists("tw_swarm_cap") ? global.tw_swarm_cap : 14;
						if (instance_number(Enemy) >= _cap) return;
						// owner 10-28, watching the selftest: "the slimes are getting hung on the roof and never
						// falling down to where Link is" -- 4 px under the view top is inside the ceiling tiles.
						// Drop in just below the first open tile of the column instead (tw_rain_spawn_y); a
						// column that is solid all the way down is skipped this tick.
						var _span = max(16, viewXR() - viewXL() - 32);
						var _sx   = viewXL() + 16 + irandom(_span);
						var _sy   = tw_rain_spawn_y(_sx);
						if (_sy < 0) return;
						var _sid  = GameObject_create(_sx, _sy, Bot_A, 1);
						if (_sid != noone && instance_exists(_sid)) _sid.tw_spawned = true;
					},
					restore : function() { }
				});
				global.tw_toast       = tw_pick_main([_who_s + " -> SLIME RAIN rank " + string(_sl_rank) + " for " + string(round(_frames / 60)) + "s", _who_s + " -> SLIME RAIN rank " + string(_sl_rank) + " " + string(round(_frames / 60)) + "s. umbrella?", _who_s + " -> SLIME RAIN rank " + string(_sl_rank) + " " + string(round(_frames / 60)) + "s. bring a mop."]);
				global.tw_toast_timer = 240;
			}
			break;
		// rust: "degrades links wep by 2 levels" (2:49:19). The damage lookup runs two attack levels
		// lower (tw_pc_atk_level) for the effect length; the HUD level and the XP table are untouched.
		case "rust":
			global.tw_rust_lvls = 2;
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() { global.tw_rust_lvls = 2; },
				restore : function() { global.tw_rust_lvls = 0; }
			});
			global.tw_toast       = tw_pick_main([_who_s + " -> RUST: sword hits 2 levels lower for " + string(round(_frames / 60)) + "s", _who_s + " -> RUST " + string(round(_frames / 60)) + "s. butter knife."]);
			global.tw_toast_timer = 240;
			break;
		// adhd: "unable to stop moving for X seconds" (2:52:50); Gainey: "forced walk the last
		// direction you walked". Input_update2a holds the last horizontal direction whenever the
		// player lets go. Starts toward the way Link faces.
		case "adhd":
			global.tw_adhd     = true;
			global.tw_adhd_dir = (instance_exists(global.pc) && global.pc.xScale < 0) ? -1 : 1;
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() { global.tw_adhd = true;  },
				restore : function() { global.tw_adhd = false; }
			});
			global.tw_toast       = _who_s + " -> ADHD " + string(round(_frames / 60)) + "s: no stopping, no crouch";
			global.tw_toast_timer = 240;
			break;
		// ---- HALLOWEEN WEEK 2026 (owner 10-28: "add some of our own dark Halloween easter eggs") ----
		// trickortreat: chat's gamble. Heads = full heal and magic; tails = two hearts gone and three
		// Bubble skulls at the door. Halloween week only (tw_halloween), one knock per chatter per 5 min.
		case "trickortreat":
			if (!tw_halloween())
			{
				global.tw_toast       = _who_s + " -> " + tw_pick_main(["trick or treat: Oct 24 to Nov 1 only", "no candy today. Halloween week only."]);
				global.tw_toast_timer = 240;
				global.tw_apply_refused = true;
				break;
			}
			if (!instance_exists(f) || !instance_exists(global.pc)) { global.tw_apply_refused = true; break; }
			{
				if (!variable_global_exists("tw_tot_last") || !is_struct(global.tw_tot_last)) global.tw_tot_last = {};
				var _tk = string_lower(_who_s);
				if (variable_struct_exists(global.tw_tot_last, _tk) && (current_time - global.tw_tot_last[$ _tk]) < 300000 && !tw_points_is_free(_who_s))
				{
					global.tw_toast       = _who_s + " -> " + tw_pick_main(["one knock per 5 minutes", "one knock per 5 minutes. easy on the candy."]);
					global.tw_toast_timer = 180;
					global.tw_apply_refused = true;
					break;
				}
				global.tw_tot_last[$ _tk] = current_time;
				if (irandom(1) == 0 && !_no_reprieve) // VS CHAT / NO MERCY: the trick only
				{
					adjust_stat(9999, 9999);
					global.tw_toast       = _who_s + " -> " + tw_pick_main(["TREAT! full hearts and magic", "TREAT! all full. no rocks."]);
					global.tw_toast_timer = 240;
				}
				else
				{
					var _chip = min(2 * Container_AMT, max(0, f.hp - 1)); // two hearts (Codex 12-16: 16 was half a heart), never a kill (same floor as !hurt)
					if (_chip > 0) adjust_stat(-_chip, 0);
					var _skulls = 0;
					if (instance_exists(g) && g.room_type == "A" && g.gui_state == g.gui_state_NONE && !g.cutscene && g.ChangeRoom_timer <= 0 && !g.FallScene_timer)
					{
						for (var _sk = 0; _sk < 3; _sk++)
						{
							var _sid = GameObject_create(global.pc.xl - 32 + 32 * _sk, global.pc.yt - 24, BubbA, 1);
							if (_sid != noone && instance_exists(_sid)) { _sid.tw_spawned = true; _skulls++; }
						}
						global.pc.iframes_timer = max(global.pc.iframes_timer, 4);
					}
					global.tw_toast       = _who_s + " -> TRICK! two hearts gone" + (_skulls > 0 ? " and " + string(_skulls) + " skulls" : tw_pick_main(["", ". you got a rock."]));
					global.tw_toast_timer = 240;
				}
			}
			break;
		// haunt: the combo. 20 s of !dark + !ghost, three skulls, and the Castlevania boss track.
		// Any day; free during Halloween week (tw_points_cost).
		case "haunt":
			twitch_apply("dark",  "20", _who_s, "");
			twitch_apply("ghost", "20", _who_s, "");
			if (instance_exists(global.pc) && instance_exists(g) && g.room_type == "A" && g.gui_state == g.gui_state_NONE && !g.cutscene && g.ChangeRoom_timer <= 0 && !g.FallScene_timer)
			{
				for (var _hk = 0; _hk < 3; _hk++)
				{
					var _hid = GameObject_create(global.pc.xl - 48 + 48 * _hk, global.pc.yt - 32, BubbA, 1);
					if (_hid != noone && instance_exists(_hid)) _hid.tw_spawned = true;
				}
				global.pc.iframes_timer = max(global.pc.iframes_timer, 4);
			}
			// 12-19 (12-18 VOD 1:22 owner: "you zoned so it broke that"): the skulls died with the screen.
			// For the 20 s of the haunt, every new battle screen gets its three skulls again.
			array_push(global.tw_active, {
				frames  : 1200,
				zoned   : false,
				reapply : function() {
					if (!instance_exists(g) || !instance_exists(global.pc)) return;
					if (g.ChangeRoom_timer > 0) { self.zoned = true; return; }
					if (!self.zoned) return;
					if (g.room_type != "A" || g.gui_state != g.gui_state_NONE || g.cutscene || g.FallScene_timer || g.town_num > 0) return;
					self.zoned = false;
					for (var _hk2 = 0; _hk2 < 3; _hk2++)
					{
						var _hid2 = GameObject_create(global.pc.xl - 48 + 48 * _hk2, global.pc.yt - 32, BubbA, 1);
						if (_hid2 != noone && instance_exists(_hid2)) _hid2.tw_spawned = true;
					}
					global.pc.iframes_timer = max(global.pc.iframes_timer, 4);
				},
				restore : function() { }
			});
			twitch_apply("music", "poison mind", _who_s, "");
			// the song request would run the whole track; the haunt is 20 s
			for (var _hi = array_length(global.tw_active) - 1; _hi >= 0; _hi--)
			{
				var _he = global.tw_active[_hi];
				if (is_struct(_he) && variable_struct_exists(_he, "idx") && variable_struct_exists(_he, "len")) { _he.frames = min(_he.frames, 1200); _he.len = 20; break; }
			}
			global.tw_toast       = _who_s + " -> " + tw_pick_main(["HAUNTED: dark, ghosts, skulls, 20s", "HAUNTED. who ya gonna call"]);
			global.tw_toast_timer = 240;
			break;
		case "ghost":
			global.tw_ghost = true;
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() { global.tw_ghost = true;  },
				restore : function() { global.tw_ghost = false; }
			});
			global.tw_toast       = tw_pick_main([_who_s + " -> GHOSTS " + string(round(_frames / 60)) + "s. they are still there.", _who_s + " -> GHOSTS " + string(round(_frames / 60)) + "s. do not cross the streams."]);
			global.tw_toast_timer = 240;
			break;

		// crush (Lane 09-11 2:07 "Crush as a summon"): drop a palace block from above Link.
		// It falls on him or on whatever is under it (FallingBlock_update does the crushing).
		case "crush":
			if (!tw_spawn_window_ok(_v, _who_s)) break;
			if (!instance_exists(g) || g.dungeon_num <= 0)
			{	// the block lands as palace break-tiles; outside a palace that rewrites town/cave floors
				global.tw_toast       = _who_s + " -> " + tw_pick_main(["crush needs a palace", "crush needs a palace. they have ceilings."]);
				global.tw_toast_timer = 240;
				global.tw_apply_refused = true;
				break;
			}
			if (instance_exists(global.pc))
			{
				var _cr_x = (global.pc.xl + 8) & ~15;
				var _cr_y = max(viewYT() + 16, global.pc.yt - 80);
				GameObject_create(_cr_x, _cr_y, FaBlA, 1);
				global.tw_toast       = _who_s + " -> " + tw_pick_main(["CRUSH incoming", "CRUSH incoming. look up.", "CRUSH incoming. do not look up."]);
				global.tw_toast_timer = 180;
			}
			break;

		// ---- Z3 ports, round 10b (2026-09-12) --------------------------------------
		// tax: Z3's !tax/!rupeesteal. Z2 has no rupees, so it taxes EXPERIENCE: a bare
		// !tax takes 10%, "!tax N" takes N% (1..50). One-shot, hostile, never below 0.
		// XP loss is exactly what Z2's own drain enemies do (f.xpDrain), so nothing new.
		case "tax":
			if (instance_exists(f))
			{
				var _pct = clamp(_amt > 0 ? _amt : 10, 1, 50);
				var _take = ceil(f.xp * _pct / 100);
				f.xp = max(0, f.xp - _take);
				global.tw_toast       = tw_pick_main([_who_s + " -> tax: -" + string(_take) + " xp (" + string(_pct) + "%)", _who_s + " -> tax: -" + string(_take) + " xp. the king thanks you."]);
				global.tw_toast_timer = 240;
			}
			break;

		// dmgup: Z3's !dmgup -- every hit on the PC does double damage for the duration.
		// PC_take_damage multiplies by global.tw_dmg_mult after its own ring/shield maths.
		// beef (Lane 10-24 0:37:58 "beefs up the monsters on the screen, health-wise, damage-wise";
		// Discord 10-28: "hell yeah double hp and bigger sprites, let's do it"): every non-boss enemy
		// on screen, and any that shows up while it runs, gets double HP once (tw_beef tag), hits for
		// double (tw_dmg_mult, same lever as !dmgup) and is drawn 1.5x (draw_sprite_). The HP halves
		// back on restore; the size and damage simply stop.
		case "beef":
			global.tw_beef     = true;
			global.tw_dmg_mult = 2;
			with (Enemy)
			{
				// 11-20 VOD 1:09 (Lane: "what happens if you type beef on the boss?"), owner 11-21: bosses too
				if (variable_instance_exists(id, "tw_beef") && tw_beef) continue;
				if (variable_instance_exists(id, "hp") && hp > 0) { hp *= 2; tw_beef = true; }
			}
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() {
					global.tw_beef = true; global.tw_dmg_mult = 2;
					with (Enemy)
					{
						if (variable_instance_exists(id, "tw_beef") && tw_beef) continue;
						if (variable_instance_exists(id, "hp") && hp > 0) { hp *= 2; tw_beef = true; }
					}
				},
				restore : function() {
					global.tw_beef = false; global.tw_dmg_mult = 1;
					with (Enemy)
					{
						if (variable_instance_exists(id, "tw_beef") && tw_beef) { if (hp > 0) hp = max(1, hp div 2); tw_beef = false; }
					}
				}
			});
			global.tw_toast       = tw_pick_main([_who_s + " -> BEEF " + string(round(_frames / 60)) + "s: mobs 2x hp, 2x damage", _who_s + " -> BEEF " + string(round(_frames / 60)) + "s. wheres the beef?"]);
			global.tw_toast_timer = 240;
			break;
		case "dmgup":
			global.tw_dmg_mult = 2;
			array_push(global.tw_active, {
				frames  : _frames,
				reapply : function() { global.tw_dmg_mult = 2; },
				restore : function() { global.tw_dmg_mult = 1; }
			});
			global.tw_toast       = tw_pick_main([_who_s + " -> DOUBLE DAMAGE " + string(round(_frames / 60)) + "s", _who_s + " -> DOUBLE DAMAGE " + string(round(_frames / 60)) + "s. dodge."]);
			global.tw_toast_timer = 240;
			break;

		// attrition: Z3's !attrition -- life drips away for the duration (2 pts every 20
		// frames = 6/s, a bare !hurt is 16). Floors at 8 pts: it hurts, it never kills.
		case "attrition":
			array_push(global.tw_active, {
				frames  : _frames,
				tick    : 0,
				reapply : function() {
					self.tick++;
					if (self.tick mod 20 == 0 && instance_exists(f) && f.hp > 8) f.hp = max(8, f.hp - 2);
				},
				restore : function() { }
			});
			global.tw_toast       = tw_pick_main([_who_s + " -> ATTRITION " + string(round(_frames / 60)) + "s", _who_s + " -> ATTRITION " + string(round(_frames / 60)) + "s. drip drip."]);
			global.tw_toast_timer = 240;
			break;

		case "undeny":
			// Lane 09-25 (3:50:48-3:51:23): re-casting !deny only EXTENDED it and he had to
			// wait it out mid-boss -- the dev got bitten too. "!undeny" == "!deny off",
			// "!undeny jump" == "!deny jump off". Falls through into the deny parser.
			_arg = "off " + string(_arg);
		case "deny":
			// HOSTILE (Z3 port, adapted): temporarily block a control family via the
			// same pc_lock levers. "!deny spell", "!deny jump", "!deny upstab",
			// "!deny downstab", "!deny upthrust", "!deny downthrust", "!deny all"
			// (every control except walking -- !root is the full stop). No arg -> help.
			// Engine truth: the PLAIN forward stab has no lock bit in the OG engine
			// (can't deny it), and boots have no control lock, so unlike the Z3
			// request there is nothing to deny there.
			if (instance_exists(g))
			{
				// "!deny jump 10": the number is the seconds, not part of the name. The slug kept
				// the digits ("jump10"), matched nothing, and the documented form only ever
				// showed the help toast.
				var _dwhat = string_letters(tw_slug(_arg));
				var _dsecs = tw_num(string_digits(string(_arg)), 0);
				if (_dsecs > 0) _frames = floor(min(_dsecs, 60) * 60);
				var _dbits = 0;
				// OFF form: "!deny off", "!deny jump off", "!deny off jump" (+ clear/none/stop).
				var _doff  = false;
				if (_dwhat == "off" || _dwhat == "clear" || _dwhat == "none" || _dwhat == "stop")
				{   _doff = true;  _dwhat = "all";  }
				else if (string_copy(_dwhat, 1, 3) == "off")
				{   _doff = true;  _dwhat = string_delete(_dwhat, 1, 3);  }
				else if (string_length(_dwhat) > 3 && string_copy(_dwhat, string_length(_dwhat) - 2, 3) == "off")
				{   _doff = true;  _dwhat = string_copy(_dwhat, 1, string_length(_dwhat) - 3);  }
				if (_doff && _dwhat == "") _dwhat = "all";
				// Engine bits (PC_update_attack_1 / PC_update_vertical): ATK1 = standing
				// stab, ATK2 = crouching stab (d-held on the ground), ATK3 = down-thrust
				// (the jump-down attack), ATK4 = up-thrust. What Lane calls "downstab" is
				// ATK3 -- on 09-11 "!deny downstab" locked his crouch stab instead
				// (2:14:53 "it denies the sword, but it didn't deny downstab ... he just
				// needs to redefine what downstab is as crouchstab"). So: downstab ==
				// downthrust, and the crouch one is crouchstab. Same for upstab == upthrust.
				switch (_dwhat)
				{
					case "spell":  case "magic":                             _dbits = PC_LOCK_SPEL; break;
					case "jump":                                             _dbits = PC_LOCK_JUMP; break;
					case "stab":   case "highstab": case "sword":            _dbits = PC_LOCK_ATK1; break;
					case "crouchstab": case "lowstab": case "duckstab":
					case "crouch": case "duck":                              _dbits = PC_LOCK_ATK2; break;
					case "downstab": case "downthrust": case "thrust":
					case "dstab":  case "down":                              _dbits = PC_LOCK_ATK3; break;
					case "upstab": case "upthrust": case "ustab": case "up": _dbits = PC_LOCK_ATK4; break;
					case "all":      case "everything":          _dbits = PC_LOCK_JUMP | PC_LOCK_ATK1 | PC_LOCK_ATK2 | PC_LOCK_ATK3 | PC_LOCK_ATK4 | PC_LOCK_SPEL; break;
					default:
						global.tw_toast       = "deny: spell jump stab all upstab downstab crouchstab";
						global.tw_toast_timer = 300;
						global.tw_apply_refused = true; // a help message is not a 25-pt effect
						break;
				}
				if (_dbits != 0 && _doff)
				{
					// Lifting a deny is HELP -- blocked in VS / challenge like every other
					// reprieve, except for the broadcaster, who can always free themselves.
					if (_no_reprieve && !tw_points_is_free(_who))
					{
						global.tw_toast       = _who_s + " -> undeny BLOCKED" + ((variable_global_exists("tw_vs_mode") && global.tw_vs_mode) ? " (VS CHAT)" : " (CHALLENGE: NO REPRIEVE)");
						global.tw_toast_timer = 180;
						global.tw_apply_refused = true;
					}
					else if (tw_deny_clear(_dbits) > 0)
					{
						global.tw_toast       = _who_s + " -> undeny " + ((_dwhat == "all" || _dwhat == "everything") ? "all" : _dwhat);
						global.tw_toast_timer = 180;
					}
					else
					{
						global.tw_toast       = _who_s + " -> " + tw_pick_main(["nothing is denied", "nothing is denied. yet."]);
						global.tw_toast_timer = 180;
						global.tw_apply_refused = true; // no charge for a no-op
					}
				}
				else if (_dbits != 0)
				{
					g.pc_lock |= _dbits;
					array_push(global.tw_active, {
						deny    : true, // tw_deny_clear finds its own entries by this tag
						frames  : _frames,
						bits    : _dbits,
						reapply : function() { if (instance_exists(g)) g.pc_lock |= self.bits;  },
						restore : function() { if (instance_exists(g)) g.pc_lock &= ~self.bits; }
					});
					global.tw_toast       = _who_s + " -> deny " + string(_arg);
					global.tw_toast_timer = 180;
				}
			}
			break;

		// !kill / !killlink REMOVED 2026-09-28 (owner: too OP -- "we don't want easy-mode
		// murder Lane"; never used live). !poison is the lethal option: slow, and it can be
		// healed through. Don't re-add a one-shot kill verb.

		case "poison":
			// HOSTILE: a DoT that CAN kill -- the missing middle between !hurt (instant
			// chip) and !curse (mild, floored at 1 HP, can never kill). 2 HP once a
			// second for the duration; same clamped lever, nothing persistent.
			if (instance_exists(f))
			{
				array_push(global.tw_active, {
					frames  : _frames,
					tick    : 60,
					reapply : function() {
						self.tick--;
						if (self.tick <= 0)
						{
							self.tick = 60;
							if (instance_exists(f) && f.hp > 0)
							{
								adjust_stat(-2, 0);
								// Codex 12-16: adjust_stat clamps HP at 0 but never sets is_dead -> Link walked on with an empty bar
								if (f.hp <= 0 && instance_exists(global.pc) && !global.pc.is_dead && instance_exists(g) && g.room_type == "A") global.pc.is_dead = true;
							}
						}
					}
				});
			}
			break;

		case "suggest":
			// Catch the idea firehose in-band: lane invites ideas on stream constantly
			// ("if you know any things that might be cool to add... let me know").
			// Appends to chat_suggestions.txt next to the save/config files.
			// the selftest's !suggest row must never land in the owner's real inbox
			var _sf = file_text_open_append(working_directory + ((variable_global_exists("tw_selftest") && global.tw_selftest) ? "_tw_selftest_suggestions.txt" : "chat_suggestions.txt"));
			if (_sf != -1)
			{
				file_text_write_string(_sf, string(_who_s) + ": " + string(_arg));
				file_text_writeln(_sf);
				file_text_close(_sf);
				global.tw_toast       = _who_s + " -> " + tw_pick(["logged. gainey will read it. maybe.", "logged. gainey reads it. lane wont.", "logged. no promises.", "logged. the pile grows."]);
				global.tw_toast_timer = 240;
			}
			break;

		default:
			_known                = false;
			global.tw_toast       = "unknown: " + _v;
			global.tw_toast_timer = 180;
			break;
	}

	// ── TWITCH MESSENGER FAIRY (Navi herald) ───────────────────────────────────────
	// A recognized command fired (not the unknown/default case): summon the Navi-blue
	// herald that pops in, hovers while the toast shows, then flies back off-screen.
	// One messenger at a time: if it's already on screen, just RE-ARM its hover (and
	// pull it back in if it was already leaving) so it rides out the new command rather
	// than stacking a second fairy. Gated on tw_enabled (already true past the top gate).
	// death-toast assists (chat's polite-assassin meta): who last helped, who last hurt
	if (_known)
	{
		// a command that did nothing ("already at 1 HP", "needs a palace", a help toast) earns no
		// credit: the death plate and !kills counted those, a free way up the leaderboard
		var _queued_only = (variable_global_exists("tw_apply_queued") && global.tw_apply_queued); // a swarm that is only waiting
		global.tw_apply_queued = false;
		if (!global.tw_apply_refused && !_queued_only) switch (_v)
		{
			case "heal": case "mp": case "refill": case "1up": case "life": case "fairy": case "fary":
			case "invuln": case "link": case "unchicken": case "undeny": case "freeze": case "stun": case "smite": case "clearscreen": case "flashbang":
				global.tw_last_helper = _who_s; global.tw_last_helper_t = current_time; tw_mood_verb(_who_s, true); break;
			case "hurt": case "drain": case "poison": case "catslap": case "tax": case "dmgup":
			case "attrition": case "curse": case "spawn": case "swarm": case "steal": case "rob": case "thief":
			case "pickpocket": case "slow": case "confuse": case "disorient": case "dark": case "flip": case "root":
			case "deny": case "ice": case "icefloor": case "shrink": case "challenge": case "meth": case "stasis": case "ghost": case "crush": case "reshuffle":
			case "slimed": case "rust": case "adhd": // 10-24 !suggest round
			case "haunt": // Halloween week
			case "beef": // Lane 10-28
			case "ambush": // 11-08 overworld blobs
			case "prison": // Lane 11-09
			case "boulder": // Lane 11-09
				global.tw_last_hurter = _who_s; global.tw_last_hurter_t = current_time; global.tw_last_hurt_verb = _v; tw_mood_verb(_who_s, false); break;
		}
		if (!global.tw_apply_refused && !_queued_only) tw_chat_count(_who_s, _v); // RUN CARD (12-25)

		// EFFECT TIMERS strip: tag whatever this verb just pushed onto tw_active with the verb
		// and the chatter. Done here, once, instead of at ~40 push sites.
		if (variable_global_exists("tw_active") && is_array(global.tw_active))
		{
			for (var _ti = _n_active_before; _ti < array_length(global.tw_active); _ti++)
			{
				var _te = global.tw_active[_ti];
				if (!is_struct(_te)) continue;
				if (!variable_struct_exists(_te, "verb")) _te.verb = _v;
				if (!variable_struct_exists(_te, "who"))  _te.who  = _who_s;
			}
		}
	}

	// 12-25: a plate that is only the command word gets a quip 1 time in 3
	if (_known && !global.tw_apply_refused && global.tw_toast == _who_s + " -> " + _v && irandom(2) == 0)
	{
		var _quip = tw_verb_quip(_v);
		if (_quip != "") global.tw_toast = _who_s + " -> " + _quip;
	}

	if (_known && global.tw_enabled && global.tw_apply_ok == false) global.tw_apply_ok = !global.tw_apply_refused;
	global.tw_apply_refused = false;

	if (_known && global.tw_enabled)
	{
		// 69/420 nod -- appended after whatever the verb's own toast says.
		// 12-25: a few more numbers, and only when the plate has room for the whole tail.
		if (_num_tail != "" && global.tw_toast_timer > 0 && tw_toast_tail_fits(global.tw_toast, _num_tail)) global.tw_toast += _num_tail;

		if (global.tw_apply_ok)
		{
			// 10-09 VOD 1:25:35, Lane: "please add in a sound". One short cue the moment a command
			// actually lands (not on a refusal), so he hears chat touch the game without reading the
			// toast. cmd_sound=0 turns it off, cmd_sound_name= picks another asset; a bad name is silent.
			// Rate-limited: at most one blip every 2 s, so a chat spamming commands cannot
			// machine-gun it (owner: the low-HP beep already taught us how fast that gets old).
			if (variable_global_exists("tw_cmd_sound") && global.tw_cmd_sound)
			{
				if (!variable_global_exists("tw_cmd_sound_last")) global.tw_cmd_sound_last = -100000;
				if (current_time - global.tw_cmd_sound_last >= 2000)
				{
					var _cs = asset_get_index(string(global.tw_cmd_sound_name));
					if (_cs != -1 && audio_exists(_cs)) { aud_play_sound(_cs); global.tw_cmd_sound_last = current_time; }
				}
			}
			// 10-09 VOD 1:14:50, Lane: "I don't know what Cat Slap does." He never opens the help
			// card, so the first time each verb lands in a session its own !help line is toasted.
			// Once per verb per session; first_use_hint=0 turns it off.
			if (variable_global_exists("tw_first_use_hint") && global.tw_first_use_hint
			&&  variable_global_exists("tw_seen_verbs") && !variable_struct_exists(global.tw_seen_verbs, _v))
			{
				global.tw_seen_verbs[$ _v] = true;
				var _hl = tw_help_line(_v);
				if (_hl != "") tw_toast_push(_hl, "", "info", "chat");
			}
		}
		if (!instance_exists(obj_twitch_fairy))
		{
			// spawn coords are cosmetic -- Create repositions to just off the screen edge.
			if (instance_exists(global.pc)) instance_create(global.pc.x, global.pc.y, obj_twitch_fairy);
			else                            instance_create(0, 0, obj_twitch_fairy);
		}
		else
		{
			with (obj_twitch_fairy)
			{
				hover_timer = 180;                               // re-arm the hover
				if (phase == 2) { phase = 0; phase_timer = 0; }  // was leaving -> come back
			}
		}

		// Navi "HEY LISTEN" easter egg. Was 1 in 10,000 commands: Gainey 10-24 (2:03:11) "not once
		// have I ever heard her say hey listen" -- a 300-command stream had a 3% chance. Now 1 in 150
		// (about twice a stream). Clip ripped from the owner's OoT ROM 12-18; NAVI VOICE row turns it off.
		if (irandom(149) == 0) tw_navi_say(tw_navi_pick(global.tw_last_hurt_verb == _v));
	}
}


/// @description  tw_verb_is_friendly(verb, arg) -- does it help Link, or at least leave him alone? (HELPERS ONLY row)
/// verb = after tw_alias_verb. Unknown and new verbs are NOT friendly until they are put in here.
function tw_verb_is_friendly(_v, _arg = "") {
	static _ok = [
		"heal","mp","refill","fairy","fary","1up","life","invuln","speed","link","unchicken","undeny",
		"protect","prtc","shield","reflect","rflc","jump","fire","thunder","thun","enigma","spel","summon","summ",
		"freeze","stun","smite","clearscreen","present","gift","presents","sleigh","santa","hohoho",
		"music","np","nowplaying","track","song","z2song","points","pts","bal","top","kills","bet","bounty",
		"help","version","ver","build","suggest","donothing","rip","blip","coincidence","getfed",
		"toasty","taunt","heylisten","fatality","friendship","flawless","finisher","babality",
		"niceshot","whatasave","calculated","savage","closeone","okay","faking","gg","ez","wow","noproblem","thanks",
		"mybad","sorry","omg","holycow","sick","needboost","igotit","taketheshot","thisisrl"
	];
	if (_v == "spell" || _v == "magic")
	{   // the FAIRY spell can make a chicken of him: every other spell is fine
		var _a = string_lower(tw_trim(string(_arg)));
		return _a != "" && _a != "fairy" && _a != "fary" && _a != "cucco" && _a != "cuco" && _a != "chicken" && _a != "random";
	}
	for (var _i = 0; _i < array_length(_ok); _i++) if (_ok[_i] == _v) return true;
	return false;
}


/// @description  zalia_build_day() -- "2026-12-24", the day this build was made. The compiler fills it in.
function zalia_build_day() {
	var _d = GM_build_date, _m = date_get_month(_d), _day = date_get_day(_d);
	return string(date_get_year(_d)) + "-" + (_m < 10 ? "0" : "") + string(_m) + "-" + (_day < 10 ? "0" : "") + string(_day);
}


/// @description  tw_navi_pick(nasty) -- which line: half the time "Hey! Listen!", else WATCH OUT when chat
/// hurt Link, LOOK or HELLO when it did not. Same 1 in 150 roll for all of them.
function tw_navi_pick(_nasty) {
	if (irandom(1) == 0) return "snd_navi_heylisten";
	if (_nasty) return "snd_navi_watchout";
	return (irandom(1) == 0) ? "snd_navi_look" : "snd_navi_hello";
}


/// @description  tw_kahn_words(sample) -- the !taunt plate says what the sample says.
function tw_kahn_words(_s) {
	switch (_s)
	{
		case "snd_kahn_best": return "IS THAT YOUR BEST?";
		case "snd_kahn_fool": return "YOU WEAK PATHETIC FOOL";
		case "snd_kahn_nuthin": return "YOU ARE NOTHING.";
		case "snd_kahn_bow2me": return "BOW TO ME.";
		case "snd_kahn_feelpower": return "FEEL THE POWER!";
		case "snd_kahn_willdie": return "YOU WILL DIE, MORTAL.";
		case "snd_kahn_neverwin": return "YOU WILL NEVER WIN.";
		case "snd_kahn_laugh1": case "snd_kahn_laugh2": return tw_pick(["HA HA HA HA.", "ITS OFFICIAL. YOU SUCK."]);
	}
	return "SHAO KAHN taunts you";
}

/// @description  tw_navi_say(asset name) -- one Navi line now, unless the NAVI VOICE row is off. Returns true if it played.
function tw_navi_say(_name = "snd_navi_heylisten") {
	if (variable_global_exists("tw_navi_voice") && !global.tw_navi_voice) return false;
	var _s = asset_get_index(_name);
	if (_s == -1 || !audio_exists(_s)) return false;
	aud_play_sound(_s);
	var _on = audio_is_playing(_s);
	if (_on) tw_navi_fly();
	return _on;
}

/// @description  tw_navi_fly() -- she flies across the whole screen, past Link, while she talks (owner 12-25). One Navi at a time:
/// the messenger fairy already on screen turns into the flight.
function tw_navi_fly() {
	if (!instance_exists(g) || !instance_exists(global.pc) || g.room_type != "A") return;
	if (!instance_exists(obj_twitch_fairy)) instance_create(global.pc.x, global.pc.y, obj_twitch_fairy);
	with (obj_twitch_fairy)
	{
		cross     = 150;                                             // frames for the way across (2.5 s, longer than her longest line)
		cross_t   = 0;
		cross_dir = (global.pc.x > g.view_xl_og + VIEW_W_OG_) ? -1 : 1;    // in from the far side, so she has room to fly
	}
}


/// @description  tw_slug(value) -- lowercase, letters+digits only. Used to compare a chat
/// request against a track name without caring about spaces, underscores, case or punctuation.
/// Chat types "Bloody Tears"; the jukebox display name is "CASTLEVANIA2_BLOODYTEARS_BODY".
/// Both slug to a form where a substring test actually does what a human expects.
/// @description  tw_deny_clear(bits) -- lift ONLY the pc_lock bits that !deny entries hold.
/// Trims each matching tw_active deny entry (drops it once it holds nothing), so a
/// partial "!undeny jump" leaves the rest of a "!deny all" running on its timer.
/// Returns how many entries it touched (0 = nothing was denied).
function tw_deny_clear(_bits) {

	var _n = 0;
	for (var _i = array_length(global.tw_active) - 1; _i >= 0; _i--)
	{
		var _e = global.tw_active[_i];
		if (!variable_struct_exists(_e, "deny")) continue;
		var _hit = _e.bits & _bits;
		if (_hit == 0) continue;
		if (instance_exists(g)) g.pc_lock &= ~_hit;
		_e.bits &= ~_hit;
		_n++;
		if (_e.bits == 0) array_delete(global.tw_active, _i, 1);
	}
	return _n;
}


function tw_slug(_s) {

	var _str = string_lower(string(_s));
	var _out = "";
	var _len = string_length(_str);
	for (var _i = 1; _i <= _len; _i++)
	{
		var _c = string_char_at(_str, _i);
		var _o = ord(_c);
		if ((_o >= 48 && _o <= 57) || (_o >= 97 && _o <= 122)) _out += _c; // 0-9, a-z
	}
	return _out;
}


/// @description  tw_boots_tiles(have) -- make the overworld agree with whether Link holds the boots
/// RIGHT NOW. 10-24 (owner, after Lane's stream): "!steal boots" never stopped him walking on water.
/// g_Room_Start converts the boots water tiles to walkable tiles (dg_solid/dg_tsrc) once, when the
/// overworld loads, so clearing f.items&ITM_BOOT later changes nothing until the room reloads.
/// have=false puts those cells back to the default grids; have=true redoes the conversion (the same
/// call the boots pickup makes). Both continents. The drawn layer is rebuilt only when the overworld
/// is the live room and Link is standing still (mid-step the layer is being pixel-shifted; a rebuild
/// then would snap it, and the edge refresh picks the new cells up anyway).
function tw_boots_tiles(_have) {
	if (!variable_global_exists("OVERWORLD") || !instance_exists(global.OVERWORLD)) return;
	if (_have)
	{
		Overworld_tile_change_2a(global.OVERWORLD.TileChangeEvent_TYPE_BOOT1);
	}
	else
	{
		with (global.OVERWORLD)
		{
			for (var _k = ds_grid_width(dg_ChangeTiles_Boots) - 1; _k >= 0; _k--)
			{
				var _c = (dg_ChangeTiles_Boots[#_k,0] >> 0) & $FF;
				var _r = (dg_ChangeTiles_Boots[#_k,0] >> 8) & $FF;
				dg_solid[#_c,_r] = dg_solid_def[#_c,_r];
				dg_tsrc[#_c,_r]  = dg_tsrc_def[#_c,_r];
			}
		}
	}
	with (global.OVERWORLD)
	{
		if (instance_exists(g) && g.anarkhyaOverworld_MAIN && variable_instance_exists(id, "dg_anarkhya_tsrc_boots"))
		{
			for (var _k = ds_grid_width(dg_anarkhya_tsrc_boots) - 1; _k >= 0; _k--)
			{
				var _owrc = dg_anarkhya_tsrc_boots[#_k,0];
				var _c = (_owrc >> 0) & $FF;
				var _r = (_owrc >> 8) & $FF;
				dg_anarkhya_tsrc[#_c,_r] = _have ? dg_anarkhya_tsrc_boots[#_k,1] : dg_anarkhya_tsrc_def[#_c,_r];
			}
		}
		if (instance_exists(g) && g.room_type == "C" && !dest_dist)
		{
			var _ox = (((pcrc >> 0) & $FF) << SHIFT) + (T_SIZE >> 1) - DRAW_W_;
			var _oy = (((pcrc >> 8) & $FF) << SHIFT) + (T_SIZE >> 1) - DRAW_H_;
			Overworld_refresh_tiles(_ox, _oy);
		}
	}
}


/// @description  tw_num(value, default) -- parse a number out of a queue field WITHOUT ever throwing.
/// real() raises on a non-numeric string, which would crash the step; this hand-rolls a
/// guaranteed-valid numeric string (optional leading '-', at most one '.') before calling real().
function tw_num(_s, _def) {

	if (is_real(_s)) return _s;

	var _str = string(_s);
	var _out = "";
	var _dot = false;
	var _len = string_length(_str);
	for (var _i = 1; _i <= _len; _i++)
	{
		var _c = string_char_at(_str, _i);
		var _o = ord(_c);
		if      (_o >= 48 && _o <= 57)          { _out += _c;             } // 0-9
		else if (_c == "-" && _out == "")        { _out += _c;             } // minus only as first char
		else if (_c == "." && !_dot)             { _out += _c; _dot = true; } // at most one dot
	}

	if (_out == "" || _out == "-" || _out == "." || _out == "-.") return _def;
	return real(_out);
}


/// @description  tw_spell_bit(name) -- map a spell name to its SPL_* bit (0 if unknown).
function tw_spell_bit(_name) {

	switch (_name)
	{
		case "protect": case "prtc": case "shield": return SPL_PRTC;
		case "jump":                                return SPL_JUMP;
		case "life":    case "heal":                return SPL_LIFE;
		case "fairy":   case "fary":                return SPL_FARY;
		case "fire":                                return SPL_FIRE;
		case "reflect": case "rflc":                return SPL_RFLC;
		case "spell":   case "enigma": case "spel": return SPL_SPEL;
		case "thunder": case "thun":                return SPL_THUN;
		case "summon":  case "summ":                return SPL_SUMM;
		case "cucco":   case "cuco":                return SPL_CUCO;
		default:                                    return 0;
	}
}


/// @description  tw_clean_command(verb) -- normalize a chat verb before dispatch:
/// lowercase, strip EVERYTHING that isn't a-z/0-9/underscore. Chatters paste a
/// combining-grapheme char (U+034F) after commands -- visible in the raw rips as
/// "!slow ͏" -- and it made the verb compare fail silently on four different
/// streams. This also eats stray "-heal"/"! heal" punctuation forms.
/// (trailing-digit splitting like "!hurt4" lives in twitch_irc_handle_line,
/// which owns the argument split; this only guarantees a clean token.)
function tw_clean_command(_verb) {

	var _str = string_lower(string(_verb));
	var _out = "";
	var _len = string_length(_str);
	for (var _i = 1; _i <= _len; _i++)
	{
		var _c = string_char_at(_str, _i);
		var _o = ord(_c);
		if ( (_o >= 48 && _o <= 57)   // 0-9
		||   (_o >= 97 && _o <= 122)  // a-z
		||   _c == "_" )
		{
			_out += _c;
		}
	}
	return _out;
}


/// @description  tw_spawn_obj(name) -- map a GAME-MASTER enemy name to its object index.
/// All of these are normal, fightable enemies that already exist in this project and have
/// valid version-1 ("01") objver property data. Empty name -> a sensible default (Daira).
/// A NON-empty unknown name returns undefined -- the caller fizzles with the valid list
/// (lane himself hit this with "!spawn fire"; silent default-spawn read as a broken verb).
/// 10-24 (Gainey): the whole free-standing enemy table. Each row = [object, versions, name]. Versions
/// are the data table's "01".."0N" entries in GameObjectData_Create (colour / strength variants).
/// Left out on purpose: bosses, spawner-driven mobs (Bago, Boggnipp, Tyell), shoreline/sand/
/// placement-bound ones (Zora is kept because it was always here; Moa, Leever, Geldarm, Growkke,
/// Stallakk, Snaraa, Wheep, Fenser, BossBot are not) and anything that is a projectile or hazard.
function tw_spawn_table() {
	static _t = [
		[DairA,     2, "daira"],      [MoblA,     3, "moblin"],   [MoblB, 1, "grunt"],      [GoriA,    3, "goriya"],
		[ZoraA,     1, "zora"],       [StalA,     2, "stalfos"],  [StfnA, 1, "stalfoon"],   [Ache01,   2, "bat"],
		[Atta01,    1, "atta"],       [Myu_A,     1, "myu"],      [Bot_A, 4, "bot"],        [Aneru01,  3, "aneru"],
		[Aruroda01, 1, "aruroda"],    [Bagin01,   2, "bagin"],    [Blooby, 2, "blooby"],    [Boon01,   1, "boon"],
		[BubbA,     5, "bubble"],     [CappA,     2, "capper"],   [DeelA, 2, "deeler"],     [DoomA,    1, "doomknocker"],
		[FokkA,     2, "fokka"],      [FokuA,     1, "fokkeru"],  [GlzmA, 2, "gellzem"],    [GeruA,    3, "geru"],
		[GeruB,     2, "rockgeru"],   [GiruA,     1, "girubokku"],[GumaA, 1, "guma"],       [IrKnA,    3, "ironknuckle"],
		[LowdA,     2, "lowder"],     [MagnA,     2, "magnot"],   [MagoA, 1, "mago"],       [Mau_A,    2, "mau"],
		[MegmA,     1, "megmat"],     [MobyA,     1, "moby"],     [Octorok01, 3, "octorok"],[Ra__A,    4, "ra"],
		[TektA,     1, "tektite"],    [WizaA,     1, "wizard"],   [WosuA, 2, "wosu"],       [Eyenocc,  1, "eyenocc"]
	];
	return _t;
}
/// @description  tw_spawn_vers(obj) -- the versions of obj that really have data in dm_go_prop, ascending.
/// "v2" in chat means the 2nd of this list. BubbA's $10 (dormant, cannot be killed) is not offered.
function tw_spawn_vers(_obj) {
	var _list = [];
	var _name = object_get_name(_obj);
	for (var _v = 1; _v <= $FF; _v++)
	{
		if (_obj == BubbA && (_v & $10)) continue;
		if (!is_undefined(g.dm_go_prop[? _name + hex_str(_v) + STR_HP])) array_push(_list, _v);
	}
	if (array_length(_list) == 0) array_push(_list, 1);
	return _list;
}
function tw_spawn_table_random() {
	var _t = tw_spawn_table();
	return _t[irandom(array_length(_t) - 1)];
}
/// name -> [object, versions, name], or undefined. "" = the default Daira.
function tw_spawn_row(_name) {
	if (_name == "") return [DairA, 2, "daira"];
	// chat spellings that are not the table name
	switch (_name)
	{
		case "dair":                       _name = "daira";       break;
		case "mobl":  case "mob":          _name = "moblin";      break;
		case "gori":                       _name = "goriya";      break;
		case "stal":  case "skeleton":     _name = "stalfos";     break;
		case "ache":                       _name = "bat";         break;
		case "slime": case "slimes":       _name = "bot";         break;
		case "eye":   case "eyeball":      _name = "eyenocc";     break;
		case "knight": case "iron": case "ironknuckles": case "darknut": _name = "ironknuckle"; break;
		case "lizard": case "lizalfos":    _name = "daira";       break;
		case "spider":                     _name = "deeler";      break;
		case "wiz": case "wizzrobe":       _name = "wizard";      break;
		case "octo":                       _name = "octorok";     break;
		case "rock": case "rockthrower":   _name = "rockgeru";    break;
		case "bird": case "fokker":        _name = "fokka";       break;
		case "bubbles":                    _name = "bubble";      break;
	}
	var _t = tw_spawn_table();
	for (var _i = 0; _i < array_length(_t); _i++) if (_t[_i][2] == _name) return _t[_i];
	return undefined;
}

/// name -> object index, or undefined. Kept for !bounty / !vote (twitch_vote.gml), which count
/// instances by object; the spawn verb itself uses tw_spawn_row for the version count.
function tw_spawn_obj(_name) {
	var _r = tw_spawn_row(string_lower(string(_name)));
	return is_undefined(_r) ? undefined : _r[0];
}

/// @description  tw_rain_spawn_y(x) -- the y to drop a rained-in mob at for column x: just under the first
/// NON-solid tile scanning down from the top of the view (the ceiling is usually 1-2 rows of solid tiles).
/// -1 when the column has no open tile in the top half of the view (a wall), so the caller skips it.
function tw_rain_spawn_y(_x) {
	if (!variable_global_exists("dg_solid") || !ds_exists(global.dg_solid, ds_type_grid)) return -1;
	var _col = _x >> 3;
	if (_col < 0 || _col >= ds_grid_width(global.dg_solid)) return -1;
	var _row  = max(0, viewYT() >> 3);
	var _stop = min(ds_grid_height(global.dg_solid) - 1, _row + ((VIEW_H_OG >> 3) >> 1));
	while (_row <= _stop)
	{
		var _t = global.dg_solid[#_col,_row];
		if (is_undefined(_t) || (_t & $FF) != TID_SOLID1) return (_row << 3) + 2;
		_row++;
	}
	return -1;
}

/// @description  tw_pc_atk_level() -- the attack level the sword damage is looked up at: f.level_atk,
/// lowered by !rust while it runs (never below 1).
function tw_pc_atk_level() {
	var _l = f.level_atk;
	if (variable_global_exists("tw_rust_lvls") && global.tw_rust_lvls > 0) _l = max(1, _l - global.tw_rust_lvls);
	return _l;
}

/// (nothing calls this; it only keeps the original closing brace below attached to a function)
function tw_spawn_obj_legacy_() {
	return undefined;
}


/// @description  tw_spawn_window_ok(verb, who) -- gate for the hostile spawn verbs
/// (!spawn / !swarm). REPRO-WINDOW GUARD for Lane's 2026-08-28 "crashed it on a boss"
/// report: twitch verbs execute from twitch_poll()/twitch_irc_step() near the TOP of
/// g_Step, BEFORE the gui/cutscene gates lower in the frame -- so a pack spawned inside
/// the boss-defeat tally/jar cutscene stayed hostile while the player was locked out of
/// acting, until the segment transition cleared the room ~20s later ("I'm stuck, dude!
/// I can't do regular things now"). Refuse those windows with a visible toast instead.
/// Normal gameplay -- including live boss FIGHTS -- is gui_state NONE with no cutscene
/// or fall transition running, so it is unaffected.
function tw_spawn_window_ok(_v, _who_s) {

	// Hostile GOB spawns only make sense in side-scroll scenes ("A" = scenes/towns/
	// palaces). On the overworld map ("C") or menus/title ("B") the spawn pipeline
	// bails silently (encounter/update-list guards) -- Lane's "swarm says it's
	// supposed to work but... this screen is not good" (08-14 [0:21:15]). Say why.
	if (instance_exists(g) && g.room_type != "A")
	{
		global.tw_toast       = _who_s + " -> " + string(_v) + " needs a battle screen";
		global.tw_toast_timer = 180;
		global.tw_apply_refused = true;
		return false;
	}

	// ChangeRoom_timer: a vote, a queued swarm or a drop-file can land mid room-change, when
	// global.pc and room_type "A" still describe the room being torn down.
	if (instance_exists(g)
	&&  (g.gui_state != g.gui_state_NONE
	||  g.cutscene
	||  g.FallScene_timer
	||  g.ChangeRoom_timer > 0))
	{
		global.tw_toast       = _who_s + " -> " + string(_v) + " fizzled (busy)";
		global.tw_toast_timer = 180;
		global.tw_apply_refused = true;
		return false;
	}
	return true;
}

/// @description  tw_cucco_unmorph() -- drop the FAIRY bit the way the game's own un-cast does.
/// A chicken is half Link's height, so it rests 8 px lower than he does. cast_spell() lifts
/// him by that 8 px before the form changes (tier 2 back to human); the chat chicken only
/// cleared the bit, so every chat chicken that wore off left Link 8 px INSIDE the floor: he
/// read as touching a wall on both sides and a knockback could not move him (selftest
/// 2026-10-01: !catslap moved 0 px after any !arise, 31 px without one). Feet stay where
/// they were; only his head goes up. The bit test makes a second call a no-op.
///
/// ONLY where he has room to stand. Under a ceiling too low for Link (the headroom test is
/// cast_spell's own: rows are 8 px, he needs 4) nothing is lifted and the un-morph behaves
/// exactly as it always did -- that is the "chicken wore off in a tight spot" case the owner
/// ruled expected on 2026-08-15, and it is not this function's business to change it.
/// Side-scroll rooms only: on the overworld map the same 8 px would knock him off the grid.
function tw_cucco_unmorph() {
	if (!instance_exists(g)) return;
	if ((g.spells_active & SPL_FARY) && g.room_type == "A" && instance_exists(global.pc) && global.pc.is_cucco)
	{
		with (global.pc)
		{
			var _row_under = yb >> 3;
			    _row_under = find_row_solid(TID_SOLID1|TID_ONEWY1, x>>3, _row_under,    1,0, _row_under);
			var _row_above = find_row_solid(TID_SOLID1,            x>>3, _row_under-1, -1,0, 0);
			if (_row_under - _row_above > 4) set_xy(id, x, y - 8);
		}
	}
	g.spells_active &= ~SPL_FARY;
}

/// @description  tw_force_link_form() -- end every chat-cast !arise now (frames -> 0 so the
/// normal expiry path restores exactly what it would have restored) and drop the fairy bit.
/// If the player was fairy/cucco BEFORE chat touched him, the arise entry's had_fary keeps
/// its restore from stripping that; we only clear the bit ourselves when no such entry
/// says otherwise.
function tw_force_link_form() {
	var _keep_bit = false;
	if (variable_global_exists("tw_active") && is_array(global.tw_active))
	{
		for (var _i = 0; _i < array_length(global.tw_active); _i++)
		{
			var _e = global.tw_active[_i];
			if (is_struct(_e) && variable_struct_exists(_e, "had_fary"))
			{
				if (_e.had_fary) _keep_bit = true;
				_e.frames = 0; // expire on the next tick -> its restore() runs
			}
		}
	}
	if (!_keep_bit && instance_exists(g))
	{
		tw_cucco_unmorph();
		// Tier-2 form is FARY && CuccoSpell2_Active; the real cast toggles Active, so leaving
		// it at 1 with FARY cleared would make the player's next cast "turn back to human"
		// while already human. Clear both, the same state a real un-cast leaves.
		g.CuccoSpell2_Active = 0;
	}
}


/// @description  tw_effects_clear_all(on_death) -- restore + drop every timed chat effect.
/// Lane 09-25: "It's still ice floor from before ... wasn't expecting the ice floor to stick"
/// (3:09:16, right after a death) and the chat chicken "persisted through two game loads"
/// (2:48:28): tw_active was only ever emptied at boot, so reapply() kept re-asserting ice /
/// FAIRY / locks onto the next life and even onto a freshly loaded file. Called from the
/// death transition (PC_update_death) and file_load. on_death keeps entries tagged
/// keep_on_death (!challenge lasts the palace, not one life). Returns how many it cleared.
function tw_effects_clear_all(_on_death, _session = true) {

	// A !swarm typed off a battle screen waits in tw_swarm_queue for the next one; left
	// alone it landed on the first fight of the next life, or of a freshly loaded file.
	if (variable_global_exists("tw_swarm_queue") && is_array(global.tw_swarm_queue))
	{
		// a queued swarm was paid for when it was queued; one that never lands is refunded
		for (var _qi = 0; _qi < array_length(global.tw_swarm_queue); _qi++)
		{
			var _qe = global.tw_swarm_queue[_qi];
			if (is_struct(_qe) && variable_struct_exists(_qe, "paid") && _qe.paid > 0) tw_points_add(_qe.payer, _qe.paid);
		}
		global.tw_swarm_queue = [];
	}

	// Codex 12-16: a vote begun on one life fired on the next (or on a freshly loaded file); queued splash steps with a
	// gameplay callback (the Babality shrink) outlived the reset; chat boulders survived the panic button.
	if (_session && !_on_death && variable_global_exists("tw_vote") && is_struct(global.tw_vote))
	{
		if (variable_struct_exists(global.tw_vote, "voters") && ds_exists(global.tw_vote.voters, ds_type_map)) ds_map_destroy(global.tw_vote.voters);
		global.tw_vote = undefined;
	}
	if (_session && !_on_death && variable_global_exists("tw_splash_queue") && is_array(global.tw_splash_queue))
	{
		for (var _si = array_length(global.tw_splash_queue) - 1; _si >= 0; _si--)
		{
			var _se = global.tw_splash_queue[_si];
			if (is_struct(_se) && variable_struct_exists(_se, "fn") && is_method(_se.fn)) array_delete(global.tw_splash_queue, _si, 1);
		}
	}
	if (_session && !_on_death)
	{
		if (variable_global_exists("tw_boulder_pending")) global.tw_boulder_pending = undefined;
		tw_boulder_restore();
		// audit 12-17 #6: the sleigh, the present boxes and the cameo guests are session state too
		if (variable_global_exists("tw_sleigh_p")) { global.tw_sleigh_p = -1; global.tw_sleigh_owed = 0; }
		with (all)
		{
			if ((variable_instance_exists(id, "tw_present") && tw_present > 0) || variable_instance_exists(id, "tw_cameo")) instance_destroy();
		}
		if (variable_global_exists("tw_cameo_room_n")) global.tw_cameo_room_n = 0;
	}

	// !flute waiting for the overworld: a death keeps it, a file load hands the points back
	if (!_on_death && variable_global_exists("tw_flute_pending") && is_struct(global.tw_flute_pending))
	{
		if (global.tw_flute_pending.paid > 0) tw_points_add(global.tw_flute_pending.payer, global.tw_flute_pending.paid);
		global.tw_flute_pending = undefined;
	}

	if (!variable_global_exists("tw_active") || !is_array(global.tw_active)) return 0;
	var _n = 0;
	for (var _i = array_length(global.tw_active) - 1; _i >= 0; _i--) // newest first: had_fary chains unwind in order
	{
		var _e = global.tw_active[_i];
		if (_on_death && is_struct(_e) && variable_struct_exists(_e, "keep_on_death") && _e.keep_on_death) continue;
		if (is_struct(_e) && variable_struct_exists(_e, "restore") && is_method(_e.restore)) _e.restore();
		array_delete(global.tw_active, _i, 1);
		_n++;
	}
	return _n;
}


/// @description  tw_kills_top(n) -- "name x3, name x1" for the n chatters with the most kills this session.
function tw_kills_top(_n, _short = false) { // _short: names cut to 8 so three fit the plate
	if (!variable_global_exists("tw_kills") || !ds_exists(global.tw_kills, ds_type_map)) return "";
	var _rows = [];
	var _k = ds_map_find_first(global.tw_kills);
	while (!is_undefined(_k))
	{
		array_push(_rows, { who : string(_k), n : global.tw_kills[? _k] });
		_k = ds_map_find_next(global.tw_kills, _k);
	}
	if (array_length(_rows) == 0) return "";
	array_sort(_rows, function(_a, _b) { return _b.n - _a.n; });
	var _out = "";
	for (var _i = 0; _i < min(_n, array_length(_rows)); _i++)
		_out += (_i > 0 ? ", " : "") + (_short ? string_copy(_rows[_i].who, 1, 8) + " " : _rows[_i].who + " x") + string(_rows[_i].n);
	return _out;
}

/// @description  tw_kills_add(who) -- credit one runner death to a chatter; returns their new total.
function tw_kills_add(_who) {
	if (!variable_global_exists("tw_kills") || !ds_exists(global.tw_kills, ds_type_map)) global.tw_kills = ds_map_create();
	var _k = string_lower(string(_who));
	var _n = global.tw_kills[? _k];
	_n = (is_undefined(_n) ? 0 : _n) + 1;
	global.tw_kills[? _k] = _n;
	return _n;
}


// ---- !PRISON (Lane 11-09) ---------------------------------------------------------------
#macro TW_PRISON_COOLDOWN_MS 600000 // 10 minutes, chat-wide (Lane: "so you can't stun lock a seed")
#macro TW_PRISON_WAVES       3
#macro TW_PRISON_PER_WAVE    3
#macro TW_PRISON_WAVE_MAX_F  3600   // 60 s: a wave mob that flew off or got stuck can't hold him forever

/// @description  tw_prison_blocks_exit(exit) -- true while a prison holds this exit shut. Only a plain
/// pit (down side, not an elevator) stays usable; see case "prison" in twitch_apply.
function tw_prison_blocks_exit(_ex) {
	if (!variable_global_exists("tw_prison_on") || !global.tw_prison_on) return false;
	if (!instance_exists(_ex)) return false;
	if ((_ex.side & $4) && (_ex.exit_type & $F0) != g.EXIT_TYPE_ELEVATOR) return false;
	return true;
}

/// @description  tw_prison_step() -- one frame of a running prison (the tw_active reapply).
/// Returns false when the prison is over (the entry's restore then calls tw_prison_end).
function tw_prison_step() {
	if (!variable_global_exists("tw_prison") || !is_struct(global.tw_prison)) return false;
	var _p = global.tw_prison;
	if (!instance_exists(g) || room != _p.rm || g.room_type != "A") return false; // left by a pit / file load
	if (instance_exists(Boss)) return false;
	if (!instance_exists(global.pc)) return true;

	// the walls: the room's own edges (no exit fires while locked, so without this he walks off screen)
	with (global.pc)
	{
		var _lo = cam_xl_min() + 8, _hi = cam_xr_max() - 8;
		if (x < _lo || x > _hi) { set_xy(id, clamp(x, _lo, _hi), y); hspd = 0; }
	}

	// paused / menu / cutscene: the waves wait
	if (g.gui_state != g.gui_state_NONE || g.cutscene || g.FallScene_timer || g.ChangeRoom_timer > 0) return true;

	if (_p.wave > 0)
	{
		_p.wave_frames++;
		var _alive = 0;
		for (var _i = 0; _i < array_length(_p.ids); _i++) if (instance_exists(_p.ids[_i])) _alive++;
		if (_alive > 0 && _p.wave_frames < TW_PRISON_WAVE_MAX_F) return true;
		if (_p.wave >= TW_PRISON_WAVES)
		{
			tw_toast_push("PRISON BREAK!", tw_pick(["you walk free", "time served", "good behavior. sort of.", "chat posted bail. kidding."]), "win");
			return false;
		}
	}
	if (_p.gap > 0) { _p.gap--; return true; }

	// next wave: random mobs from the !spawn table, harder each wave (version 1, then middle, then the top one)
	_p.wave++;
	_p.ids = [];
	_p.wave_frames = 0;
	_p.gap = 90;
	var _face = (global.pc.xScale < 0) ? -1 : 1;
	for (var _k = 0; _k < TW_PRISON_PER_WAVE; _k++)
	{
		var _row = tw_spawn_table_random();
		var _tries = 0;
		// waves 2 and 3 only draw mobs that HAVE a stronger version, or "harder" was often the same
		// one-version mob (zones selftest 11-09: half of wave 3 was v1)
		while ((_row[0] == ZoraA || (_p.wave >= 2 && array_length(tw_spawn_vers(_row[0])) < 2)) && _tries < 30) { _row = tw_spawn_table_random(); _tries++; } // Zora wants water
		var _vl  = tw_spawn_vers(_row[0]);
		var _nv  = array_length(_vl);
		var _ver = _vl[(_p.wave <= 1) ? 0 : ((_p.wave >= TW_PRISON_WAVES) ? _nv - 1 : floor((_nv - 1) / 2))];
		var _ox  = (((_k & 1) == 0) ? 1 : -1) * _face * (32 + 16 * _k);
		var _sid = GameObject_create(global.pc.xl + _ox, global.pc.yt, _row[0], _ver);
		if (_sid != noone && instance_exists(_sid)) { _sid.tw_spawned = true; array_push(_p.ids, _sid); }
	}
	global.pc.iframes_timer = max(global.pc.iframes_timer, 4);
	global.tw_prison_fast = (_p.wave >= TW_PRISON_WAVES); // FAST MUSIC on the last wave (owner 11-09)
	tw_toast_push("PRISON WAVE " + string(_p.wave) + "/" + string(TW_PRISON_WAVES) + ((_p.wave == TW_PRISON_WAVES) ? ". last one." : ""), "", "chat");
	return true;
}

/// @description  tw_prison_end() -- unlock (the exits read tw_prison_on) and stop the fast music.
/// The cooldown keeps running from when the prison started.
function tw_prison_end() {
	global.tw_prison_on   = false;
	global.tw_prison_fast = false;
	global.tw_prison      = undefined;
}


// ---- !FLUTE (Lane 11-09) -----------------------------------------------------------------
#macro TW_FLUTE_COOLDOWN_MS 600000 // 10 minutes, chat-wide, separate from !prison (owner 11-09)

/// @description  tw_flute_towns() -- column indexes into Overworld.Warp_dg_DESTINATIONS of every town Link
/// has been IN (g_Room_Start sets f.dm_quests[?STR_Warp+STR_Qualified+town] on entry; saved with the file).
/// The town he is standing on is left out when there is anywhere else to go.
function tw_flute_towns() {
	var _out = [];
	if (!variable_global_exists("OVERWORLD") || !instance_exists(global.OVERWORLD) || !instance_exists(f)) return _out;
	var _here = -1;
	with (global.OVERWORLD)
	{
		for (var _i = 0; _i < ds_grid_width(Warp_dg_DESTINATIONS); _i++)
		{
			if (!val(f.dm_quests[? STR_Warp + STR_Qualified + string(Warp_dg_DESTINATIONS[# _i, 0])])) continue;
			if (Warp_dg_DESTINATIONS[# _i, 1] == pcrc && g.room_type == "C") { _here = _i; continue; }
			array_push(_out, _i);
		}
	}
	if (array_length(_out) == 0 && _here >= 0) array_push(_out, _here);
	return _out;
}

/// @description  tw_flute_try_fire() -- start the warp now if Link is standing still on the overworld with
/// nothing else running. Returns true when it started (the pending flute is then used up).
function tw_flute_try_fire() {
	if (!variable_global_exists("tw_flute_pending") || !is_struct(global.tw_flute_pending)) return false;
	if (!instance_exists(g) || g.room_type != "C" || !variable_global_exists("OVERWORLD") || !instance_exists(global.OVERWORLD)) return false;
	if (g.gui_state != g.gui_state_NONE || g.ChangeRoom_timer > 0) return false;
	var _ok = false;
	with (global.OVERWORLD) _ok = (!dest_dist && !exit_owrc && !flute_timer && !Warp_state && !Warp_is_warping);
	if (!_ok) return false;
	var _list = tw_flute_towns();
	if (array_length(_list) == 0) { global.tw_flute_pending = undefined; return false; }
	var _idx = _list[irandom(array_length(_list) - 1)];
	with (global.OVERWORLD)
	{
		var _inst   = aud_play_sound(get_audio_theme_track(Warp_FLUTE_THEME));
		flute_timer = round(audio_sound_length(_inst) * game_get_speed(gamespeed_fps)) + 8;
		Warp_timer  = flute_timer;
		Warp_owrc   = pcrc;
		Warp_state  = Warp_state_FLUTE;
		Warp_destination_num = _idx + 1;
		Warp_is_warping = true; // chat's warp: walking off the tile does not cancel it (it also holds him still)
		global.tw_flute_last_town = string_upper(tw_trim(string_replace_all(string(Warp_dg_DESTINATIONS[# _idx, 0]), "_", " "))); // "_Ruto" -> "RUTO"
		global.tw_flute_last_owrc = Warp_dg_DESTINATIONS[# _idx, 1];
	}
	global.tw_flute_pending = undefined;
	return true;
}

/// @description  tw_flute_tick() -- a queued flute plays the moment Link is back on the overworld, still.
function tw_flute_tick() {
	if (!variable_global_exists("tw_flute_pending") || !is_struct(global.tw_flute_pending)) return;
	if (tw_flute_try_fire()) tw_toast_push("FLUTE!", "off to " + global.tw_flute_last_town, "chat");
}

// ---- !BOULDER (Lane 11-09) ---------------------------------------------------------------
#macro TW_BOULDER_MAX 15

/// @description  tw_boulder_drop(n) -- up to n boulders in a line across the tile in front of Link.
/// Returns how many were placed, or -1 when Link is mid-step (the screen cells only line up when he is still).
function tw_boulder_drop(_n) {
	if (!variable_global_exists("tw_boulders")) global.tw_boulders = [];
	if (!instance_exists(g) || g.room_type != "C" || !variable_global_exists("OVERWORLD") || !instance_exists(global.OVERWORLD)) return 0;
	var _busy = false;
	with (global.OVERWORLD) _busy = (dest_dist || exit_owrc || Warp_state || Warp_is_warping);
	if (_busy) return -1;
	var _made = 0, _cand = [];
	global.tw_boulder_sealed = false;
	with (global.OVERWORLD)
	{
		var _dx  = bit_dir(pc_dir & $3), _dy = bit_dir(pc_dir & $C);
		if (_dx == 0 && _dy == 0) _dy = 1;
		var _pc_c = pcrc & $FF, _pc_r = (pcrc >> 8) & $FF;
		var _ox  = (_dx != 0) ? 0 : 1, _oy = (_dx != 0) ? 1 : 0; // the wall runs across his path
		var _steps = [0, 1, -1, 2, -2];
		for (var _s = 0; _s < array_length(_steps) && _made < _n; _s++)
		{
			if (array_length(global.tw_boulders) + _made >= TW_BOULDER_MAX) break;
			var _c = _pc_c + _dx + _ox * _steps[_s];
			var _r = _pc_r + _dy + _oy * _steps[_s];
			if (_c < 0 || _r < 0 || _c >= ds_grid_width(dg_tsrc) || _r >= ds_grid_height(dg_tsrc)) continue;
			var _owrc = (_r << 8) | _c;
			if (_owrc == pcrc) continue;
			if (dg_solid[# _c, _r]) continue;                                   // water, rock, trees, another boulder
			if (!is_undefined(dm[? hex_str(_owrc) + STR_RmName])) continue;     // a town / cave / palace entrance
			var _rm_c = (DRAW_CLMS >> 1) + _dx + _ox * _steps[_s];
			var _rm_r = (DRAW_ROWS >> 1) + _dy + _oy * _steps[_s];
			if (!is_in_grid(_rm_c, _rm_r, DRAW_CLMS, DRAW_ROWS)) continue;
			array_push(_cand, [_c, _r, _rm_c, _rm_r]);
			_made++;
		}
		// No hammer: Lane said drop it anyway (11-09), but never seal him in. Only when he can still walk
		// to open ground or an entrance (every entrance leaves the map, which clears the boulders) does the
		// wall go down (selftest 11-09: a wall on the start island closed its only bridge).
		if (_made > 0 && !(f.items & ITM_HAMM) && !tw_boulder_way_out(_cand)) { _cand = []; _made = 0; global.tw_boulder_sealed = true; }
		for (var _q = 0; _q < array_length(_cand); _q++)
		{
			var _c = _cand[_q][0], _r = _cand[_q][1], _rm_c = _cand[_q][2], _rm_r = _cand[_q][3];
			var _owrc = (_r << 8) | _c;
			var _ukey = hex_str(_owrc) + STR_TSRC + STR_Under + STR_Boulder;
			var _rec = { c : _c, r : _r, tsrc : dg_tsrc[# _c, _r], solid : dg_solid[# _c, _r],
			             ukey : _ukey, uold : dm[? _ukey], ark : -1 };
			dm[? _ukey] = _rec.tsrc; // the hammer puts back what was here, not a path tile
			Overworld_tile_change_1a(_rm_c, _rm_r, _c, _r, (TILESET1_TS_IDX << 8) | TSRC_BOUL01, OST_SOLID1);
			if (g.anarkhyaOverworld_MAIN && g.anarkhyaOverworld_enabled)
			{
				_rec.ark = dg_anarkhya_tsrc_detail[# _c, _r];
				Overworld_tile_change_3(anarkhya_TSRC_BOULDER, _rm_c << SHIFT, _rm_r << SHIFT, anarkhya_TILE_DEPTH2, 0);
				dg_anarkhya_tsrc_detail[# _c, _r] = anarkhya_TSRC_BOULDER;
			}
			array_push(global.tw_boulders, _rec);
		}
	}
	if (_made > 0) aud_play_sound(get_audio_theme_track(dk_BlockBreak));
	return _made;
}

/// @description  tw_boulder_way_out(cells) -- with these [c,r,..] cells blocked too, can Link still walk to an
/// entrance or to open ground (300+ tiles)? A small flood fill from his tile, inside the Overworld.
function tw_boulder_way_out(_cells) {
	var _ok = false;
	with (global.OVERWORLD)
	{
		var _w = ds_grid_width(dg_solid), _h = ds_grid_height(dg_solid);
		var _seen = ds_map_create();
		for (var _i = 0; _i < array_length(_cells); _i++) _seen[? (_cells[_i][1] << 8) | _cells[_i][0]] = 1;
		var _boots = (f.items & ITM_BOOT) != 0;
		var _q = [pcrc], _head = 0;
		_seen[? pcrc] = 1;
		while (_head < array_length(_q))
		{
			var _o = _q[_head++];
			if (!is_undefined(dm[? hex_str(_o) + STR_RmName])) { _ok = true; break; } // an entrance (his own tile counts)
			if (_head >= 300) { _ok = true; break; }
			var _c0 = _o & $FF, _r0 = (_o >> 8) & $FF;
			var _nb = [[1,0],[-1,0],[0,1],[0,-1]];
			for (var _k = 0; _k < 4; _k++)
			{
				var _c = _c0 + _nb[_k][0], _r = _r0 + _nb[_k][1];
				if (_c < 0 || _r < 0 || _c >= _w || _r >= _h) continue;
				var _n = (_r << 8) | _c;
				if (!is_undefined(_seen[? _n])) continue;
				_seen[? _n] = 1;
				var _s = dg_solid[# _c, _r];
				if (_s == OST_SOLID1 || _s == OST_SOLID2) continue;
				if ((_s == OST_BOOTS1 || _s == OST_BOOTS2) && !_boots) continue;
				array_push(_q, _n);
			}
		}
		ds_map_destroy(_seen);
	}
	return _ok;
}

/// @description  tw_boulder_restore() -- put every chat boulder's cell back the way it was. Called once
/// Link is off the overworld; the map's grids outlive the room, so leaving alone would not clear them.
function tw_boulder_restore() {
	if (!variable_global_exists("tw_boulders") || !is_array(global.tw_boulders)) return 0;
	var _n = array_length(global.tw_boulders);
	if (_n == 0 || !variable_global_exists("OVERWORLD") || !instance_exists(global.OVERWORLD)) { global.tw_boulders = []; return 0; }
	with (global.OVERWORLD)
	{
		for (var _i = _n - 1; _i >= 0; _i--)
		{
			var _b = global.tw_boulders[_i];
			dg_tsrc[#  _b.c, _b.r] = _b.tsrc;
			dg_solid[# _b.c, _b.r] = _b.solid;
			if (is_undefined(_b.uold)) ds_map_delete(dm, _b.ukey); else dm[? _b.ukey] = _b.uold;
			if (_b.ark != -1) dg_anarkhya_tsrc_detail[# _b.c, _b.r] = _b.ark;
		}
	}
	global.tw_boulders = [];
	return _n;
}

/// @description  tw_boulder_tick() -- drop a boulder that waited for Link to stop; clear them all once he is off the map.
function tw_boulder_tick() {
	if (!instance_exists(g)) return;
	if (g.room_type != "C")
	{
		global.tw_boulder_pending = undefined;
		if (variable_global_exists("tw_boulders") && is_array(global.tw_boulders) && array_length(global.tw_boulders) > 0) tw_boulder_restore();
		return;
	}
	if (variable_global_exists("tw_boulder_pending") && is_struct(global.tw_boulder_pending))
	{
		var _m = tw_boulder_drop(global.tw_boulder_pending.n);
		if (_m >= 0) global.tw_boulder_pending = undefined;
	}
}
