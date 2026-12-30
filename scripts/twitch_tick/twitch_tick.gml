/// @description  twitch_tick() -- age active timed effects, re-assert/revert them, count down the toast.
// ============================================================================
// TWITCH integration -- PHASE A effect ticker.
//
// Mirrors update_game_timers(): walk global.tw_active, decrement each .frames;
// while still active, re-assert reapply-type effects (the game recomputes the
// underlying value every frame, so we re-force it); on expiry run .restore()
// and drop the entry. Also counts the on-screen toast down.
//
// Effects drain even if the system is disabled mid-effect (so a toggle-off
// cleans up), but the whole call early-exits cheaply when idle+disabled.
// ============================================================================
function twitch_tick() {

	tw_splash_step(); // MK2 splash queue (runs even with the twitch mod off: boss callouts are for everyone)
	if (variable_global_exists("tw_kahn_cd")  && global.tw_kahn_cd  > 0) global.tw_kahn_cd--;   // KAHN HECKLES spacing (12-09)
	if (variable_global_exists("tw_toasty_gap") && global.tw_toasty_gap > 0) global.tw_toasty_gap--; // 12-19: random Toasty spacing
	tw_navi_idle_tick(); // 12-19: Navi speaks on her own now and then
	if (variable_global_exists("tw_vs_timer") && global.tw_vs_timer > 0) global.tw_vs_timer--;  // VS banner (12-09)
	// toast countdown (independent of the effect list)
	if (variable_global_exists("tw_toast_timer") && global.tw_toast_timer > 0)
	{   global.tw_toast_timer--;  }

	if (variable_global_exists("tw_flash_timer") && global.tw_flash_timer > 0) global.tw_flash_timer--; // !flashbang fade

	tw_checkpoint_tick();   // rolling checkpoints (round 10d) -- independent of the twitch mod
	tw_points_tick();       // points stipend + throttled save (round 10h)
	tw_vote_tick();         // !vote clock; fires the winner through twitch_apply (twitch_vote.gml)
	tw_oneup_nudge_tick();  // "!1up" reminder after N minutes on the last life (10-09 VOD round)
	tw_swarm_tick();        // announcer: EXCELLENT when a chat pack is wiped clean (10-14 fun round)
	tw_bounty_tick();       // !bounty payouts (twitch_vote.gml), off unless bounty=1
	tw_fast_music_tick();   // FAST MUSIC: room music plays faster while !speed / !meth runs (11-08)
	tw_flute_tick();        // !flute waiting for the overworld (Lane 11-09)
	tw_boulder_tick();      // !boulder: drop when Link stops, clear when he leaves the map (Lane 11-09)
	tw_cameo_tick();        // CAMEO MOBS: guest enemies matched to the music (12-09)
	tw_xmas_tick();         // XMAS bundle timers (12-16)
	tw_runlife_tick();      // room graves, nemesis, chat mood (12-25, twitch_runlife)

	if (!variable_global_exists("tw_active")) return;

	// !challenge ends the moment the palace is left (round 10c). g_Room_Start zeroes dungeon_num
	// for every room that is not a scene, the death and next-life screens included, so the bare
	// test ended the challenge at the first death -- the one thing keep_on_death exists to
	// prevent (selftest "edge" 2026-10-01: "switched off in rmB_Death, dungeon_num=0"). Those two
	// screens are the only exception: a game over, the continue screen and the title all end it,
	// or the flip would follow the player out and mirror the menus.
	if (variable_global_exists("tw_challenge") && global.tw_challenge && instance_exists(g) && g.dungeon_num <= 0
	&&  room != rmB_Death && room != rmB_NextLife)
	{   global.tw_challenge = false;  }

	// queued swarms land on the next live battle screen, 60 frames after it settles
	if (variable_global_exists("tw_swarm_queue") && array_length(global.tw_swarm_queue) > 0 && instance_exists(g))
	{
		if (!variable_global_exists("tw_room_live_frames")) global.tw_room_live_frames = 0;
		if (g.room_type == "A" && g.gui_state == g.gui_state_NONE && !g.cutscene && !g.FallScene_timer && g.ChangeRoom_timer <= 0 && instance_exists(global.pc))
		{
			global.tw_room_live_frames++;
			if (global.tw_room_live_frames >= 60 && global.tw_enabled)
			{
				var _sq = global.tw_swarm_queue[0];
				array_delete(global.tw_swarm_queue, 0, 1);
				global.tw_room_live_frames = 0;
				twitch_apply("swarm", string(_sq.n), _sq.who, "");
			}
		}
		else global.tw_room_live_frames = 0;
	}

	// cheap idle exit: disabled with nothing pending
	if ((!variable_global_exists("tw_enabled") || !global.tw_enabled)
	&&  array_length(global.tw_active) == 0)
	{   return;  }

	// ── FLAWLESS BOSS CALLOUT (B65) ─────────────────────────────────────────────
	// Copy supplied by chat itself (asm0deus, 09-04: "Flawless victory, fatility,
	// babality, humaliation, FRIENDSHIP, TOASTY"). Track per room: a live Boss sets
	// tw_boss_seen; any PC hit while one is alive dirties the fight (PC_take_damage);
	// when the boss count drops to zero in the SAME room (no transition), a clean
	// fight that lasted >5s earns a random finisher toast. tw_boss_room_loading
	// swallows the no-boss frames inside a room transition so walking OUT of a boss
	// room alive never counts as a kill.
	if (variable_global_exists("tw_boss_seen"))
	{
		if (g.ChangeRoom_timer > 0)
		{   global.tw_boss_room_loading = true;  }
		else if (global.tw_boss_room_loading)
		{   // new room is live -- fresh fight
			tw_bets_refund();           // a bet on a boss Link walked away from goes back (no-op when the book is empty)
			global.tw_boss_room_loading = false;
			global.tw_boss_seen         = false;
			global.tw_boss_damaged      = false;
			global.tw_boss_pc_died      = false;
			global.tw_boss_frames       = 0;
		}

		// Lane 09-18 (3:58:23): dying to a boss awarded the BOSS a FLAWLESS VICTORY. Death
		// has paths that never touch PC_take_damage (barrier/backwall/pit set is_dead
		// directly), and the death-room exit isn't a ChangeRoom_timer transition -- so a
		// dead or missing PC dirties the fight here, where the finisher is decided.
		if (global.tw_boss_seen
		&& (!instance_exists(global.pc) || global.pc.is_dead || f.hp <= 0))
		{
			// KAHN HECKLES (12-09): one line for the death, on the frame it is first seen
			if (!global.tw_boss_pc_died && instance_exists(global.pc) && (global.pc.is_dead || f.hp <= 0)) tw_kahn_heckle("death");
			global.tw_boss_damaged = true;  global.tw_boss_pc_died = true;
		}

		if (instance_exists(Boss))
		{
			if (!global.tw_boss_seen)
			{
				global.tw_boss_fight_said = false; global.tw_boss_finishhim_said = false;
				// 12-09 MK round: a fresh fight. Kahn gets his two lines back; the VS banner goes up.
				global.tw_kahn_fight_n = 0; global.tw_kahn_death_said = false; global.tw_kahn_cd = 600; // no taunt in the first 10 s
				tw_vs_start();
			}
			global.tw_boss_seen = true;
			global.tw_boss_frames++;
			if (global.tw_boss_frames == 1 || (global.tw_boss_frames mod 30) == 0) // CHAT JOKES {boss}: remember who this was
			{   with (Boss) { global.tw_last_boss = object_get_name(object_index); break; }  }
			// announcer pack (10-14): FIGHT! once the boss has been up a second.
			if (!global.tw_boss_fight_said && global.tw_boss_frames == 60) { global.tw_boss_fight_said = true; tw_announce("snd_mk2_fight"); }
			// FINISH HIM. Lane 10-24 (1:52:10, 2:25:15, 2:45:50 ...): it fired right after FIGHT at
			// EVERY boss entry. Boss_init_1 sets HPBar_units_full = 0 and only the boss's own battle
			// update fills it through Boss_HPBar_udp(), so at frame 121 the "quarter bar" test read 0.
			// HPBar_can_draw is what udp flips on, so it is the "bar is live" gate. Gainey's ruling
			// (chat 2:26:40): only when Link has taken 0 hits and the boss is one hit from dead -- the
			// last bar unit (udp clamps units_full to >= 1 while hp > 0, so 1 == last unit).
			if (!global.tw_boss_finishhim_said && global.tw_boss_frames > 120 && !global.tw_boss_damaged)
			{
				var _low = false;
				with (Boss) { if (variable_instance_exists(id, "HPBar_can_draw") && HPBar_can_draw
				              && variable_instance_exists(id, "HPBar_units_full") && HPBar_units_full == 1 && hp > 0) _low = true; }
				if (_low) { global.tw_boss_finishhim_said = true; tw_announce("snd_mk2_finishhim"); }
			}
		}
		else if (global.tw_boss_seen && !global.tw_boss_room_loading)
		{
			global.tw_boss_seen = false;
			var _flaw = (!global.tw_boss_damaged && global.tw_boss_frames > 300);
			// !bet book (10-14): the fight is over, pay the right side
			tw_bets_resolve(global.tw_boss_pc_died ? "death" : (_flaw ? "flawless" : "win"));
			if (_flaw)
			{
				// Lane 09-11 (3:45:24): "all I did was get some green text at the bottom there ...
				// we want a little cutscene where the screen goes dark." Owner: the real MK2 splash.
				tw_flawless_event("");
			}
			// ROCKET LEAGUE (round 11): the consolation prize. A boss that died after landing a
			// hit isn't flawless, so it gets the RL plate instead of the MK2 splash -- the two
			// branches are exclusive, no kill ever throws both.
			else if (variable_global_exists("tw_rl") && global.tw_rl && global.tw_boss_damaged
			     &&  !global.tw_boss_pc_died) // a death gets no finisher of any kind
			{   tw_toast_push(tw_pick_main(["CALCULATED.", "WHAT A PLAY!", "SIIIICK!"]), "", "win");  }
			global.tw_boss_damaged = false;
			global.tw_boss_pc_died = false;
			global.tw_boss_frames  = 0;
		}
	}

	for (var _i = array_length(global.tw_active) - 1; _i >= 0; _i--)
	{
		var _e = global.tw_active[_i];
		_e.frames--;

		if (_e.frames > 0)
		{
			if (variable_struct_exists(_e, "reapply") && is_method(_e.reapply)) _e.reapply();
		}
		else
		{
			if (variable_struct_exists(_e, "restore") && is_method(_e.restore)) _e.restore();
			array_delete(global.tw_active, _i, 1);
		}
	}
}

/// @description  tw_track_pretty(asset_name) -- "mus_CV3_MadForest" -> "CV3 MAD FOREST".
/// Same first step as the jukebox list (drop "mus_", upper-case), plus underscores to
/// spaces, CamelCase split, and the ripper suffixes (_1a / _Body) dropped.
function tw_track_pretty(_name) {
	var _n = string(_name);
	if (string_copy(_n, 1, 4) == "mus_") _n = string_delete(_n, 1, 4);
	if (string_length(_n) > 3 && string_copy(_n, string_length(_n) - 2, 3) == "_1a")   _n = string_copy(_n, 1, string_length(_n) - 3);
	if (string_length(_n) > 5 && string_copy(_n, string_length(_n) - 4, 5) == "_Body") _n = string_copy(_n, 1, string_length(_n) - 5);
	var _out = "";
	var _prev = "";
	for (var _i = 1; _i <= string_length(_n); _i++)
	{
		var _c = string_char_at(_n, _i);
		if (_c == "_") { _out += " "; _prev = " "; continue; }
		// lower->Upper boundary or letter->digit boundary gets a space
		var _is_up  = (_c == string_upper(_c)) && (_c != string_lower(_c));
		var _is_dig = (string_digits(_c) == _c) && (_c != "");
		var _p_low  = (_prev != "") && (_prev == string_lower(_prev)) && (_prev != string_upper(_prev));
		var _p_dig  = (_prev != "") && (string_digits(_prev) == _prev);
		if (_out != "" && _prev != " " && ((_is_up && _p_low) || (_is_dig && !_p_dig && _prev != " ") || (!_is_dig && _p_dig && !_is_up && _prev != " ")))
			_out += " ";
		_out += _c;
		_prev = _c;
	}
	return string_upper(_out);
}

/// @description  tw_nowplaying_set(sound, is_intro) -- called from aud_play_sound for every
/// audiogroup_mus start. Records the current track and arms the NOW PLAYING toast once per
/// distinct body track. Layered-channel parts and utility assets (the jukebox's own
/// exclusion list) never announce. Lane's chat asks "what song is this" on every stream
/// (CHAT_IDEAS_2026-09-10, culture notes) -- this and !song answer it.
function tw_nowplaying_set(_snd, _is_intro) {
	if (is_string(_snd) || is_undefined(_snd) || _snd < 0) return;
	if (_is_intro) return;
	var _name = audio_get_name(_snd);
	if (_name == "mus_gain") return;
	if (string_pos("Square1_1a", _name) > 0 || string_pos("Triangle_Square", _name) > 0
	||  string_pos("Square1_only", _name) > 0 || string_pos("Square2_1a", _name) > 0) return;
	if (string_pos("_Intro", _name) > 0) return;
	// NO SFX/JINGLE TOASTS (owner 2026-09-16, from the p1 VOD: "remove sound effects from
	// toast ... the whole point of the toast is to tell what music's playing"). Short cues
	// (get-spell, level-up, item-get, fanfares, chimes) live in audiogroup_mus so they funnel
	// through here and were being announced like tracks. Suppress them by their name markers;
	// real tracks are named after their game/stage and never carry these.
	if (string_pos("GetSpell", _name) > 0 || string_pos("LevelUp", _name) > 0
	||  string_pos("Fanfare", _name) > 0  || string_pos("ItemGet", _name) > 0
	||  string_pos("Get_Item", _name) > 0 || string_pos("Jingle", _name) > 0
	||  string_pos("Container", _name) > 0 || string_pos("Rescued", _name) > 0
	||  string_pos("Victory", _name) > 0) return;
	global.tw_np_asset = _snd;
	global.tw_np_name  = tw_track_pretty(_name);
	if (!variable_global_exists("tw_np_enabled") || global.tw_np_enabled)
	{
		if (!variable_global_exists("tw_np_last") || global.tw_np_last != _name)
		{
			global.tw_np_timer = 300; // 5 s
		}
	}
	global.tw_np_last = _name;
}

/// @description  tw_splash_enqueue(sprite, sound, wait_frames, toast) -- queue one splash step.
/// sprite/sound may be -1 (sound-only step, or silent sprite). wait = frames to hold before
/// this step starts (after the previous one ends). toast = "" or a line for the small toast.
/// fn = optional method run the frame this step STARTS (10-24: Babality rides the queue so its
/// jingle and shrink land after FLAWLESS VICTORY instead of over it).
function tw_splash_enqueue(_spr, _snd, _wait, _toast, _dur = 0, _y = -1, _corner = false, _fn = undefined) {
	if (!variable_global_exists("tw_splash_queue") || !is_array(global.tw_splash_queue)) global.tw_splash_queue = [];
	array_push(global.tw_splash_queue, { spr : _spr, snd : _snd, wait : _wait, toast : _toast, dur : _dur, y : _y, corner : _corner, fn : _fn });
}

/// @description  tw_oneup_nudge_tick() -- 10-09 VOD 2:22:55, Lane: "I want my lives back, I've been
/// playing with one life for like an hour." !1up exists; nobody in chat used it. After
/// tw_oneup_nudge_min minutes on the last life a toast reminds chat, then the clock restarts.
/// Off when the mod is off, in VS / !challenge mode (1up is refused there anyway), on the
/// overworld / menus (no PC instance), or with oneup_nudge=0.
function tw_oneup_nudge_tick() {
	if (!variable_global_exists("tw_oneup_nudge_min") || global.tw_oneup_nudge_min <= 0) return;
	if (!variable_global_exists("tw_enabled") || !global.tw_enabled) return;
	if (!variable_global_exists("pc_lives")) return;
	var _blocked = (variable_global_exists("tw_vs_mode") && global.tw_vs_mode)
	            || (variable_global_exists("tw_challenge") && global.tw_challenge);
	if (_blocked || global.pc_lives > 1 || !instance_exists(global.pc)) { global.tw_oneup_nudge_frames = 0; global.tw_oneup_nudge_total = 0; return; }
	global.tw_oneup_nudge_frames++;
	var _fps = game_get_speed(gamespeed_fps); if (_fps <= 0) _fps = 60;
	if (global.tw_oneup_nudge_frames < global.tw_oneup_nudge_min * 60 * _fps) return;
	global.tw_oneup_nudge_frames = 0;
	global.tw_oneup_nudge_total += global.tw_oneup_nudge_min; // the real time on this life, not the setting
	var _on = tw_pick_pair([["LAST LIFE FOR {N} MIN", "CHAT: !1UP GIVES LINK A LIFE"], ["{N} MIN ON ONE LIFE", "CHAT: !1UP. HE EARNED IT."], ["STILL ON THE LAST LIFE", "CHAT: !1UP. OR WATCH HIM SWEAT"], ["ONE LIFE. {N} MINUTES.", "!1UP IS RIGHT THERE, CHAT"]]);
	if (global.tw_oneup_nudge_total >= 60 && irandom(1) == 0) _on = ["LAST LIFE FOR AN HOUR", "CHAT. !1UP. COME ON."];
	tw_toast_push(string_replace(_on[0], "{N}", string(global.tw_oneup_nudge_total)), _on[1], "info", "chat");
}

/// @description  tw_splash_step() -- per-frame driver: advances the playing splash at the
/// arcade's frame rate, then starts the next queued step once the wait elapses.
function tw_splash_step() {
	if (!variable_global_exists("tw_splash_spr")) return;
	if (global.tw_splash_spr >= 0)
	{
		var _fps = game_get_speed(gamespeed_fps); if (_fps <= 0) _fps = 60;
		global.tw_splash_frame += 54.70684 / _fps;             // MK2 arcade = 54.706840 Hz
		if (global.tw_splash_dur > 0)
		{
			// looping mode (the flashing FLAWLESS VICTORY line): cycle for dur frames
			global.tw_splash_dur--;
			// selftest "splash" mode: one screenshot of the Toasty pop mid-hold (see Dev_Bugprobe_Step)
			if (variable_global_exists("tw_splash_corner") && global.tw_splash_corner
			&&  global.tw_splash_dur == global.tw_splash_dur_total - 20
			&&  variable_global_exists("tw_selftest_mode") && global.tw_selftest_mode == "splash") tws_shot("toasty");
			if (global.tw_splash_frame >= sprite_get_number(global.tw_splash_spr)) global.tw_splash_frame -= sprite_get_number(global.tw_splash_spr);
			if (global.tw_splash_dur <= 0) { global.tw_splash_spr = -1; global.tw_splash_frame = 0; }
		}
		else if (global.tw_splash_frame >= sprite_get_number(global.tw_splash_spr))
		{
			global.tw_splash_spr   = -1;
			global.tw_splash_frame = 0;
		}
		return;
	}
	if (global.tw_splash_wait > 0) { global.tw_splash_wait--; return; }
	if (!is_array(global.tw_splash_queue) || array_length(global.tw_splash_queue) == 0) return;
	var _e = global.tw_splash_queue[0];
	array_delete(global.tw_splash_queue, 0, 1);
	if (_e.wait > 0)
	{
		// hold first, then start: re-queue at the front with wait cleared
		global.tw_splash_wait = _e.wait;
		array_insert(global.tw_splash_queue, 0, { spr : _e.spr, snd : _e.snd, wait : 0, toast : _e.toast, dur : _e.dur, y : _e.y,
		                                          corner : (variable_struct_exists(_e, "corner") && _e.corner),
		                                          fn     : (variable_struct_exists(_e, "fn") ? _e.fn : undefined) });
		return;
	}
	if (is_string(_e.toast) && _e.toast != "")
	{
		global.tw_toast       = _e.toast;
		global.tw_toast_timer = 240;
	}
	if (variable_struct_exists(_e, "fn") && is_method(_e.fn)) _e.fn();
	// Toasty (10-09 VOD): a corner pop instead of a centre banner. The draw block slides it in
	// from the right edge and back out, no screen dim; dur_total is what the slide is timed from.
	global.tw_splash_corner    = (variable_struct_exists(_e, "corner") && _e.corner);
	global.tw_splash_dur_total = _e.dur;
	if (_e.snd >= 0 && audio_exists(_e.snd)) aud_play_sound(_e.snd);
	if (_e.spr >= 0 && sprite_exists(_e.spr))
	{
		global.tw_splash_spr   = _e.spr;
		global.tw_splash_frame = 0;
		global.tw_splash_dur   = _e.dur;
		global.tw_splash_cur_y = (_e.y >= 0) ? _e.y : global.tw_splash_y;
	}
}

/// @description  tw_flawless_event(which) -- the flawless-boss celebration. "" = random
/// finisher, "fatality" / "friendship" force one, "flawless" = announcer + text only.
/// Sequence (mirrors the arcade): FLAWLESS VICTORY announcer + text, ~1.3 s, then the
/// finisher splash with its own announcer sample. Assets by name so a missing import
/// degrades to the old text toast instead of crashing.
function tw_flawless_event(_which) {
	if (variable_global_exists("tw_splash_enabled") && !global.tw_splash_enabled)
	{
		global.tw_toast       = global.tw_mk_strings[irandom(array_length(global.tw_mk_strings) - 1)];
		global.tw_toast_timer = 240;
		return;
	}
	var _s_flaw = asset_get_index("snd_mk2_flawless");
	var _s_fat  = asset_get_index("snd_mk2_fatality");
	var _s_frd  = asset_get_index("snd_mk2_friendship");
	var _p_fat  = asset_get_index("spr_mk2_fatality");
	var _p_frd  = asset_get_index("spr_mk2_friendship");
	var _p_fvt  = asset_get_index("spr_mk2_flawless_text");
	// The arcade's own FLAWLESS VICTORY line (8-frame white/red flash, ripped), looped for
	// ~1.8 s under the announcer, mid-screen like the arcade (row 112 of 254 -> GUI y 106).
	if (_p_fvt >= 0) tw_splash_enqueue(_p_fvt, _s_flaw, 0, "", 100, 106);
	else             tw_splash_enqueue(-1,     _s_flaw, 0, "FLAWLESS VICTORY!");
	if (_which == "flawless")
	{
		// Codex review 12-16: this returned before the Toasty step, so !toasty (11-20) never showed Toasty. A forced
		// one rides the FLAWLESS line; the plain FLAWLESS event stays Toasty-free (the 1-in-N pop belongs to the finisher).
		// 12-17 owner: Toasty is its own thing now (tw_toasty_pop / the downthrust roll); the FLAWLESS line carries nothing.
		return;
	}
	// BABALITY (10-14 fun round): a flawless while Link is !shrink-ed is always one; otherwise a
	// babality= percent roll. The arcade jingle plus a baby-sized Link for three seconds, no fatality.
	if (_which == "")
	{
		var _small = instance_exists(global.pc) && variable_instance_exists(global.pc, "tw_scale_mul") && global.pc.tw_scale_mul < 1;
		var _pct   = variable_global_exists("tw_babality_pct") ? global.tw_babality_pct : 15;
		if (asset_get_index("snd_mk2_babality") >= 0 && (_small || irandom(99) < _pct)) _which = "babality";
	}
	// 10-24 (Lane 2:25:34 "you did it at the same time as Flawless Victory"): the Babality used to
	// fire the instant the fight ended, over the queued FLAWLESS line. Now it is a queue step like
	// Fatality/Friendship: same 20-frame gap, the jingle is the step's sound, the plate and the
	// shrink start with it. tw_announce's announcer gate is kept.
	if (_which == "babality")
	{
		var _s_bab = asset_get_index("snd_mk2_babality");
		if (variable_global_exists("tw_announcer") && !global.tw_announcer) _s_bab = -1;
		tw_splash_enqueue(-1, _s_bab, 20, "", 0, -1, false, function() { tw_babality(); });
		return;
	}
	if (_which == "") _which = (irandom(1) == 0) ? "fatality" : "friendship";
	if (_which == "friendship" && _p_frd >= 0) tw_splash_enqueue(_p_frd, _s_frd, 20, "");
	else if (_p_fat >= 0)                       tw_splash_enqueue(_p_fat, _s_fat, 20, "");
	else { global.tw_toast = "FATALITY."; global.tw_toast_timer = 240; }
	// 12-17: the finisher no longer rolls Toasty (owner: separate things). The splash selftest still wants its frame.
	if (variable_global_exists("tw_selftest_mode") && global.tw_selftest_mode == "splash") tw_toasty_enqueue();
}

/// @description  tw_toasty_enqueue() -- 10-09 VOD 2:53:59, Lane: "We need to get Claude to put Toasty
/// in there for us, popping out of the corner of the screen." MK2's Dan Forden head pops in at the
/// bottom-right with the "Toasty!" yell. Rides the splash queue after the finisher, as a corner
/// pop (no dim, slides in from the right edge and back out over ~1.3 s). Assets by name, like the
/// rest of the MK2 set: spr_mk2_toasty (origin TOP-LEFT, arcade pixels) + snd_mk2_toasty. Until
/// they are imported this is a no-op. toasty= in twitch_config.txt is the percent chance (50, Lane 10-14).
function tw_toasty_pop() {
	/* 12-17 owner: "is Toasty tied to flawless victory? they need to be separate things". The corner pop on its own: no
	   FLAWLESS line, no dim, the game keeps running. !toasty and the downthrust-kill roll call this. */
	if (variable_global_exists("tw_splash_enabled") && !global.tw_splash_enabled) return;
	var _p = asset_get_index("spr_mk2_toasty");
	if (_p < 0 || !sprite_exists(_p)) return;
	tw_splash_enqueue(_p, asset_get_index("snd_mk2_toasty"), 0, "", 60, -1, true);
}

function tw_toasty_kill_roll() {
	/* from damage_gob when an enemy dies: a DOWNTHRUST kill is Zelda II's uppercut -> Toasty 1 in toasty_1in (TOASTY row;
	   0 = off). Never over a splash that is already running or queued. */
	if (!instance_exists(global.pc) || global.pc.behavior != global.pc.behavior_STAB_DOWN) return;
	var _n1 = variable_global_exists("tw_toasty_1in") ? global.tw_toasty_1in : 10;
	if (_n1 <= 0 || irandom(_n1 - 1) != 0) return;
	if (variable_global_exists("tw_splash_spr") && global.tw_splash_spr >= 0) return;
	if (is_array(global.tw_splash_queue) && array_length(global.tw_splash_queue) > 0) return;
	// 12-19 owner: "make Toasty trigger less often". On top of the 1 in N roll, a random pop is at least 20 minutes (owner: "we want it to scare when it pops")
	// after the last one. !toasty is not held back by this.
	if (variable_global_exists("tw_toasty_gap") && global.tw_toasty_gap > 0) return;
	global.tw_toasty_gap = 20 * 60 * 60;
	tw_toasty_pop();
}

/// @description  tw_navi_idle_tick() -- 12-19 (owner, 12-18 VOD 1:04: "sometimes Navi should speak every so often").
/// While the twitch mod is on and Link is in play, Navi says one line every 4 to 8 minutes. Follows the NAVI VOICE
/// row (tw_navi_say checks it). Quiet in cutscenes, menus, room changes and at bosses.
function tw_navi_idle_tick() {
	if (!variable_global_exists("tw_enabled") || !global.tw_enabled) return;
	if (variable_global_exists("tw_navi_voice") && !global.tw_navi_voice) return;
	if (!variable_global_exists("tw_navi_idle")) global.tw_navi_idle = (240 + irandom(240)) * 60;
	if (!instance_exists(g) || !instance_exists(global.pc) || global.pc.is_dead) return;
	if (g.gui_state != g.gui_state_NONE || g.cutscene || g.ChangeRoom_timer > 0 || instance_exists(Boss)) return;
	global.tw_navi_idle--;
	if (global.tw_navi_idle > 0) return;
	global.tw_navi_idle = (240 + irandom(240)) * 60;
	tw_navi_say(tw_navi_pick(false));
}

function tw_toasty_enqueue() {
	if (variable_global_exists("tw_splash_enabled") && !global.tw_splash_enabled) return;
	var _p = asset_get_index("spr_mk2_toasty");
	if (_p < 0 || !sprite_exists(_p)) return;
	// 11-08 owner: 1 in X, not every play of the MK things -- toasty_1in= (0 off, 2..50, default 10)
	var _n1 = variable_global_exists("tw_toasty_1in") ? global.tw_toasty_1in : 10;
	var _shot = variable_global_exists("tw_selftest_mode") && global.tw_selftest_mode == "splash"; // the splash selftest screenshots it every time
	var _force = variable_global_exists("tw_toasty_force") && global.tw_toasty_force; // !toasty (11-20): one guaranteed pop
	global.tw_toasty_force = false;
	if (!_shot && !_force && (_n1 <= 0 || irandom(_n1 - 1) != 0)) return;
	var _s = asset_get_index("snd_mk2_toasty");
	// wait 30 frames after the finisher ends, show for 60 frames (7 in / 35 hold / 18 out, see the
	// draw block); looping mode on a 1-frame sprite. The sound plays as the head starts sliding in.
	tw_splash_enqueue(_p, _s, 30, "", 60, -1, true);
}

/// @description  tw_announce(asset_name) -- one MK2 announcer line (10-14 fun round). Silent when the
/// announcer is off (announcer=0), when the MK2 SPLASH row is off, or when the sample is not imported.
function tw_announce(_name) {
	if (variable_global_exists("tw_announcer") && !global.tw_announcer) return;
	if (variable_global_exists("tw_splash_enabled") && !global.tw_splash_enabled) return;
	var _s = asset_get_index(string(_name));
	if (_s >= 0 && audio_exists(_s)) aud_play_sound(_s);
}

/// @description  tw_babality() -- the finisher variant, run by the splash queue step that
/// tw_flawless_event enqueues after the FLAWLESS line (the step plays the jingle); this adds the
/// plate and shrinks Link to 0.45 for 180 frames through a tw_active entry (same levers as
/// !shrink, so it reverts and clears on death).
function tw_babality() {
	tw_toast_push(tw_pick(["BABALITY", "BABALITY. NAP TIME."]), "", "win");
	if (!instance_exists(global.pc)) return;
	global.pc.tw_scale_mul = 0.45;
	array_push(global.tw_active, {
		frames  : 180, sc : 0.45, verb : "babality", who : "mk2",
		reapply : function() { if (instance_exists(global.pc)) global.pc.tw_scale_mul = self.sc; },
		restore : function() { if (instance_exists(global.pc)) global.pc.tw_scale_mul = 1; }
	});
}

/// @description  tw_swarm_tick() -- announcer EXCELLENT: every mob of the last chat !swarm is gone,
/// same room as it landed in, no room transition, and Link was never hit while it was up.
/// Leaving the room (or dying) just disarms it; nothing is said.
function tw_swarm_tick() {
	if (!variable_global_exists("tw_swarm_armed") || !global.tw_swarm_armed) return;
	var _loading = instance_exists(g) && g.ChangeRoom_timer > 0;
	if (room != global.tw_swarm_room || _loading || !instance_exists(global.pc) || global.pc.is_dead)
	{   global.tw_swarm_armed = false; return;  }
	var _left = 0;
	with (Enemy) { if (variable_instance_exists(id, "tw_spawned") && tw_spawned) _left++; }
	if (_left > 0) return;
	global.tw_swarm_armed = false;
	if (!global.tw_swarm_hit) tw_announce("snd_mk2_excellent");
}

/// @description  tw_fast_music_tick() -- FAST MUSIC (owner 11-08; HungSo1o 11-06 1:57:21 "speed should
/// speed up the music too", Lane loved it). Like Super Mario Bros 1 and 3 under 100 seconds: while
/// chat's !speed runs (and !meth, which fires !speed), the room music plays faster. Every track, chat's
/// !music picks included, plays through Audio.mus_rm_inst (aud_play_sound), so one pitch call covers
/// them. GameMaker pitch raises tempo AND key together, like a sped-up tape.
/// Toggle: CHAT EXTRAS > FAST MUSIC (fast_music=1/0 in twitch_config.txt), on by default. The pitch
/// is re-sent only when the track instance or the wanted pitch changes, never every frame.
function tw_fast_music_tick() {
	var _want = 1;
	if (variable_global_exists("tw_fast_music") && global.tw_fast_music
	&&  instance_exists(global.pc) && variable_instance_exists(global.pc, "tw_speed_mul")
	&&  global.pc.tw_speed_mul > 1)
	{   _want = 1.25;  }
	// !prison: the last wave plays fast (owner 11-09), same switch
	if (variable_global_exists("tw_fast_music") && global.tw_fast_music
	&&  variable_global_exists("tw_prison_fast") && global.tw_prison_fast) {   _want = 1.25;  }

	if (!variable_global_exists("tw_fast_music_inst")) { global.tw_fast_music_inst = noone; global.tw_fast_music_p = 1; }
	if (!instance_exists(Audio)) return;
	var _inst = Audio.mus_rm_inst;
	if (is_undefined(_inst) || _inst <= 0 || !audio_is_playing(_inst)) return;
	if (_inst != global.tw_fast_music_inst || _want != global.tw_fast_music_p)
	{
		audio_sound_pitch(_inst, _want);
		global.tw_fast_music_inst = _inst;
		global.tw_fast_music_p    = _want;
	}
}

// ─── 12-09 MK round: KAHN HECKLES + VS SCREEN ───────────────────────────────────
// Owner 12-09: "Shao Kahn heckling, I like that one. Don't annoy us with it, make it sparse ...
// both need toggles for purists." Both ride the boss tracker above, so like FIGHT / FINISH HIM
// they follow the twitch mod and the MK2 SPLASH master switch.

/// @description  tw_kahn_heckle(why) -- "hit": Link took a hit while a boss is up; "death": he died to it.
/// Sparse on purpose. Hit: 1 in 4, never in the first 10 s of a fight, 25 s apart, 2 a fight at most.
/// Death: 1 in 2, once per fight. Never the same line twice running. Samples are looked up by name
/// (snd_kahn_*), so a missing import is silence, not a crash.
function tw_kahn_heckle(_why) {
	if (!variable_global_exists("tw_kahn") || !global.tw_kahn) return;
	if (variable_global_exists("tw_splash_enabled") && !global.tw_splash_enabled) return;
	var _pool;
	if (_why == "death")
	{
		if (global.tw_kahn_death_said) return;
		global.tw_kahn_death_said = true;
		if (irandom(1) != 0) return;
		_pool = TW_KAHN_DEATH;
	}
	else
	{
		if (!variable_global_exists("tw_boss_seen") || !global.tw_boss_seen) return;
		// 12-19 (owner, 12-18 VOD 2:35 "I was expecting to see more Shao Kahn taunts"): 1 in 2 (was 1 in 4), 4 a fight (was 2), 20 s apart (was 25)
		if (global.tw_kahn_cd > 0 || global.tw_kahn_fight_n >= 4) return;
		if (irandom(1) != 0) return;
		_pool = TW_KAHN_HIT;
	}
	var _have = [];
	for (var _i = 0; _i < array_length(_pool); _i++)
	{
		var _a = asset_get_index(_pool[_i]);
		if (_a >= 0 && audio_exists(_a) && _pool[_i] != global.tw_kahn_last) array_push(_have, _pool[_i]);
	}
	if (array_length(_have) == 0) return;
	var _pick = _have[irandom(array_length(_have) - 1)];
	global.tw_kahn_last = _pick;
	if (_why != "death") { global.tw_kahn_fight_n++; global.tw_kahn_cd = 20 * 60; }
	aud_play_sound(asset_get_index(_pick));
}

/// @description  tw_vs_start() -- put the LINK VS <BOSS> banner up for 1.6 s (a new boss fight began).
function tw_vs_start() {
	if (!variable_global_exists("tw_vs_screen") || !global.tw_vs_screen) return;
	if (variable_global_exists("tw_splash_enabled") && !global.tw_splash_enabled) return;
	global.tw_vs_left  = "LINK";
	if (instance_exists(global.pc) && global.pc.is_cucco) global.tw_vs_left = "CUCCO";
	else if (irandom(49) == 0)                            global.tw_vs_left = "ERROR";
	else if (irandom(9) == 0)                             global.tw_vs_left = "LANE";
	global.tw_vs_name  = tw_boss_name();
	if (irandom(7) == 0)
	{
		switch (global.tw_vs_name)
		{
			case "HORSEHEAD": global.tw_vs_name = "A HORSE"; break;
			case "HELMETHEAD": global.tw_vs_name = "A HELMET"; break;
			case "REBONACK": global.tw_vs_name = "HORSE AGAIN"; break;
			case "CAROCK": global.tw_vs_name = "A WIZARD"; break;
			case "GOOMA": global.tw_vs_name = "GOOMBA?"; break;
			case "BARBA": global.tw_vs_name = "LAVA NOODLE"; break;
			case "THUNDERBIRD": global.tw_vs_name = "BIG BIRD"; break;
			case "DARK LINK": global.tw_vs_name = "ALSO LINK"; break;
		}
	}
	global.tw_vs_timer = TW_VS_FRAMES;
}

/// @description  tw_vs_draw() -- Draw GUI End. A black band across the middle third: LINK slides in
/// from the left, the boss name from the right, a red VS lands between them. Sprite-font text only
/// (no new art), sized from the live GUI height like the toasts. Fades over the last 12 frames.
function tw_vs_draw() {
	if (!variable_global_exists("tw_vs_timer") || global.tw_vs_timer <= 0) return;
	var _gw = display_get_gui_width();  if (_gw <= 0) _gw = 320;
	var _gh = display_get_gui_height(); if (_gh <= 0) _gh = 240;
	var _s    = max(1, floor(_gh / 240));
	var _font = global.dl_game_font[| global.game_font_idx];
	var _cw   = sprite_get_width(_font);
	var _el   = TW_VS_FRAMES - global.tw_vs_timer;          // frames shown so far
	var _in   = min(1, _el / 14);                           // slide-in 0..1
	var _fade = min(1, global.tw_vs_timer / 12);
	var _L = tw_font_clean(string(global.tw_vs_left), ""), _R = tw_font_clean(string(global.tw_vs_name), "");
	if (_R == "") _R = "BOSS";
	var _sn = 2 * _s;                                       // name scale
	// a long boss name must still fit its half of the screen
	if (string_length(_R) * _cw * _sn > _gw * 0.5 - 24 * _s) _sn = _s;
	var _sv = 4 * _s;                                       // VS scale
	var _bh = 56 * _s, _by = round(_gh * 0.5 - _bh * 0.5);
	var _pa = draw_get_alpha(); var _pc = draw_get_colour();
	draw_set_alpha(0.82 * _fade); draw_set_colour(c_black);
	draw_rectangle(0, _by, _gw, _by + _bh, false);
	draw_set_alpha(_fade); draw_set_colour(make_colour_rgb(248, 184, 0));
	draw_rectangle(0, _by, _gw, _by + _s, false);
	draw_rectangle(0, _by + _bh - _s, _gw, _by + _bh, false);
	var _ty = _by + round((_bh - sprite_get_height(_font) * _sn) * 0.5);
	var _lw = string_length(_L) * _cw * _sn, _rw = string_length(_R) * _cw * _sn;
	var _lx_end = round(_gw * 0.25 - _lw * 0.5), _rx_end = round(_gw * 0.75 - _rw * 0.5);
	var _lx = round(lerp(-_lw, _lx_end, _in)),   _rx = round(lerp(_gw, _rx_end, _in));
	tw_toast_text(_lx, _ty, _L, _sn, _font, make_colour_rgb(88, 216, 84));
	tw_toast_text(_rx, _ty, _R, _sn, _font, make_colour_rgb(248, 184, 0));
	if (false && tw_xmas()) { var _hs = asset_get_index("spr_xmas_hat"); /* owner 12-16: "not on names" -- off */ if (_hs >= 0) draw_sprite_ext(_hs, 0, _rx + round(_cw * _sn * 0.5), _ty + 3 * _s, _sn, _sn, 0, c_white, _fade); } // 12-16 Santa hat on the boss name
	if (_el >= 14)
	{
		// VS drops in oversized and settles (6 frames)
		var _k  = 1 + 0.6 * max(0, 1 - (_el - 14) / 6);
		var _vs = _sv * _k;
		var _vw = 2 * _cw * _vs, _vh = sprite_get_height(_font) * _vs;
		tw_toast_text(round(_gw * 0.5 - _vw * 0.5), round(_by + (_bh - _vh) * 0.5), "VS", _vs, _font, make_colour_rgb(248, 56, 0));
	}
	draw_set_alpha(_pa); draw_set_colour(_pc);
}

/// @description  tw_death_joke_line() -- a gag for the game over screen / the death plate. At most 30
/// characters (the screen is 32 wide), sprite-font characters only. The Lane line is the owner's:
/// "Lane won't even read the jokes ... which should be a joke".
function tw_death_joke_line() {
	return choose(
		"SKILL ISSUE", "GIT GUD", "WASTED", "FATALITY", "SHAO KAHN WINS", "CHAT DID THIS",
		"IT WAS THE CONTROLLER", "HAVE YOU TRIED JUMPING", "GANON SENDS HIS REGARDS",
		"I AM ERROR. YOU ARE DEAD.", "INSERT COIN TO CONTINUE", "YOUR PRINCESS IS STILL ASLEEP",
		"LANE WILL NOT READ THIS", "LANE NEVER READS THESE", "READ THE SIGNS NEXT TIME, LANE",
		"THE CHICKEN WOULD HAVE LIVED", "RETURN OF GANON, AGAIN");
}

/// @description  tw_death_exact_line() -- the plate for a round death number ("" for every other one).
function tw_death_exact_line() {
	switch (f.death_count)
	{
		case 1: return "DEATH 1. IT BEGINS.";
		case 50: return "DEATH 50. PACE YOURSELF.";
		case 69: return "DEATH 69. NICE.";
		case 100: return "DEATH 100. TRIPLE DIGITS.";
		case 420: return "DEATH 420. ALSO NICE.";
	}
	return "";
}

/// @description  tw_death_plate_line() -- a gag for the death plate (lives are left). The game over screen has
/// its own lines (GameOverScreen_Create). Half the time a line for the situation, when there is one.
function tw_death_plate_line() {
	static _any       = ["SKILL ISSUE", "GIT GUD", "WASTED", "FATALITY", "SHAO KAHN WINS", "CHAT DID THIS", "IT WAS THE CONTROLLER", "HAVE YOU TRIED JUMPING", "GANON SENDS HIS REGARDS", "I AM ERROR. YOU ARE DEAD.", "INSERT COIN TO CONTINUE", "YOUR PRINCESS IS STILL ASLEEP", "LANE WILL NOT READ THIS", "LANE NEVER READS THESE", "READ THE SIGNS NEXT TIME, LANE", "THE CHICKEN WOULD HAVE LIVED", "NOT GAME OVER. NOT YET.", "LAG. DEFINITELY LAG.", "CLIP IT", "F IN CHAT", "WORKING AS INTENDED", "NOT A BUG. THAT WAS YOU.", "THE HITBOX WAS FINE", "1988 CALLED. STILL HARD.", "LINK HAS LEFT THE CHAT", "YOU DIED", "THAT WAS THE EASY PART", "GANON DID NOT EVEN GET UP", "CHAT SAW THAT", "NEW PERSONAL WORST", "WE CAN ADD AN EASY MODE", "BLAME THE RANDO", "ANOTHER ONE", "SOME HERO", "TRY THE OTHER BUTTON", "THE DEV SAYS THAT WAS FAIR", "MOE IS WRITING THIS DOWN", "LANE, THE TEXT SAID DODGE", "STILL NOT READING, LANE?", "CHAT: TELL LANE HE DIED", "DEATH {N}. WHO IS COUNTING"];
	static _last_life = ["LAST LIFE. NO PRESSURE.", "ONE LIFE LEFT. CHAT KNOWS.", "CHAT: !1UP. OR DONT."];
	static _palace    = ["IRON KNUCKLES SAY HI", "ELEVATOR WAS RIGHT THERE"];
	static _boss      = ["{BOSS} SAYS GG", "ROUND 2. FIGHT.", "FINISH HIM. HE DID."];
	static _chicken   = ["LOSER LOSER CHICKEN DINNER", "THE CHICKEN DID NOT LIVE"];
	static _xmas      = ["MERRY CHRISTMAS. YOU DIED.", "SANTA SAW THAT", "DEAR SANTA: SEND A 1UP"];
	static _halloween = ["TRICK. NO TREAT.", "BOO. YOU DIED."];
	var _is_cucco = instance_exists(global.pc) && global.pc.is_cucco;
	var _pool = [];
	if (global.pc_lives == 1)                  _pool = array_concat(_pool, _last_life);
	if (instance_exists(g) && g.dungeon_num > 0) _pool = array_concat(_pool, _palace);
	if (instance_exists(Boss))                 _pool = array_concat(_pool, _boss);
	if (_is_cucco)                             _pool = array_concat(_pool, _chicken);
	if (tw_xmas())                             _pool = array_concat(_pool, _xmas);
	if (tw_halloween())                        _pool = array_concat(_pool, _halloween);
	var _l = (array_length(_pool) > 0 && irandom(1) == 0) ? tw_pick(_pool) : tw_pick(_any);
	if (_is_cucco && _l == "THE CHICKEN WOULD HAVE LIVED") _l = "THE CHICKEN DID NOT LIVE";
	_l = string_replace(_l, "{N}", string(f.death_count));
	return string_replace(_l, "{BOSS}", tw_boss_name());
}

/// @description  tw_title_line() -- the seasonal corner line of the title screen. By the date, never random:
/// it is drawn every frame.
function tw_title_line() {
	var _m = current_month, _d = current_day;
	if (tw_halloween())
	{
		if (_m == 11 && _d == 1)  return "CANDY HANGOVER";
		if (_m == 10 && _d == 31) return (current_hour mod 2 == 1) ? "BOO." : "HAPPY HALLOWEEN";
		if (_m == 10 && _d >= 24)
		{
			if (_d mod 3 == 1) return "ALMOST HALLOWEEN";
			if (_d mod 3 == 2) return "TRICK OR TREAT";
		}
		return "HAPPY HALLOWEEN";
	}
	if (_m == 12)
	{
		if (_d <= 12) return (_d mod 2 == 0) ? "SNOW IN HYRULE" : "MERRY CHRISTMAS";
		if (_d <= 23) return string(25 - _d) + " SLEEPS LEFT";
		if (_d == 24) return "ONE MORE SLEEP";
		if (_d == 25) return "MERRY CHRISTMAS";
		return (_d == 31) ? "ALMOST NEW YEAR" : "LEFTOVERS WEEK";
	}
	if (_m == 1 && _d <= 6) return (_d == 1) ? "HAPPY NEW YEAR" : "THE TREE STAYS UP";
	return "MERRY CHRISTMAS";
}

// ─── 12-16 XMAS bundle ─────────────────────────────────────────────────────────
// Owner 12-16: "all of them sound cool" (snow, hats, snowball beam, !present, Santa Moblin, Christmas music),
// "homebrew could be ear shattering" (real game music only). One CHAT EXTRAS row for purists + the calendar.

/// @description  tw_xmas() -- the bundle is live: XMAS MODE row on, and Dec 1 - Jan 6 (or xmas_force=1; =0 kills it).
function tw_xmas() {
	if (variable_global_exists("tw_xmas_on") && !global.tw_xmas_on) return false;
	if (variable_global_exists("tw_xmas_force"))
	{
		if (global.tw_xmas_force == 1) return true;
		if (global.tw_xmas_force == 0) return false;
	}
	var _m = current_month, _d = current_day;
	return (_m == 12) || (_m == 1 && _d <= 6);
}

/// @description  tw_xmas_dim() -- blend colour for raw-colour overlays (hat, present) so they follow the room's
/// palette brightness instead of glowing in a dark palace. White in a lit room, ~30% in the dark.
function tw_xmas_dim() {
	if (!instance_exists(g) || !variable_instance_exists(g, "RM_BRIGHTNESS_MAX") || g.RM_BRIGHTNESS_MAX <= 0) return c_white;
	var _k = clamp(g.rm_brightness / g.RM_BRIGHTNESS_MAX, 0, 1);
	return merge_colour(make_colour_rgb(72, 72, 88), c_white, _k);
}

/// @description  tw_sleigh_start(gift) -- a pass of Santa's sleigh across the top of the screen (GUI space, 5 s).
function tw_sleigh_start(_gift, _chat = false) {
	global.tw_sleigh_chat = _chat;
	global.tw_sleigh_p = 0; global.tw_sleigh_dir = choose(-1, 1); global.tw_sleigh_gift = _gift; global.tw_sleigh_dropped = false;
	var _s = asset_get_index("snd_xmas_hohoho"); // not imported: no clean voice sample in the owned Christmas games (12-16)
	if (_s >= 0 && audio_exists(_s)) aud_play_sound(_s);
}

/// @description  tw_sleigh_tick() -- from tw_xmas_tick. In season a pass every 2.5-5 min while the title, the
/// overworld or a scene is up; chat !sleigh forces one. Over the middle of the screen a gift pass drops one present
/// in front of Link (side-scroll rooms, Link alive, no menu / cutscene / room change). Frozen under a menu.
function tw_sleigh_tick() {
	if (!variable_global_exists("tw_sleigh_p")) return;
	if (global.tw_sleigh_cd > 0) global.tw_sleigh_cd--;
	var _menu = instance_exists(g) && g.gui_state != g.gui_state_NONE;
	tw_sleigh_owed_tick(_menu);
	if (global.tw_sleigh_p < 0)
	{
		if (!tw_xmas() || !global.tw_sleigh_on || _menu) return;
		var _shown = instance_exists(TitleScreen) || (instance_exists(g) && (g.room_type == "A" || g.room_type == "C") && instance_exists(global.pc));
		if (!_shown) return;
		if (--global.tw_sleigh_timer > 0) return;
		global.tw_sleigh_timer = (150 + irandom(150)) * 60;
		tw_sleigh_start(true);
		return;
	}
	if (_menu) return;
	if (!tw_xmas() || !global.tw_sleigh_on) { global.tw_sleigh_p = -1; return; } // audit #4: the season / the row went off mid-pass
	global.tw_sleigh_p += 1 / 300;
	// audit #5: "dropped" only when a box really landed; the pass keeps trying until 90% of the way across.
	// audit #1: a gift is help, so NO MERCY / VS CHAT block it like they block !present.
	var _no_help = (variable_global_exists("tw_vs_mode") && global.tw_vs_mode) || (variable_global_exists("tw_challenge") && global.tw_challenge);
	if (global.tw_sleigh_gift && !global.tw_sleigh_dropped && global.tw_sleigh_p >= 0.5 && global.tw_sleigh_p <= 0.9 && !_no_help)
	{
		if (instance_exists(g) && g.room_type == "A" && instance_exists(global.pc) && !global.pc.is_dead
		&&  !g.cutscene && !g.FallScene_timer && g.ChangeRoom_timer <= 0)
		{
			var _pr = tw_present_drop("Santa", ""); /* 12-24: no free spot (a wall, a pit) = try again next frame */
			if (string_pos("PRESENT", _pr) > 0) { global.tw_sleigh_dropped = true; global.tw_toast = "SANTA -> " + _pr; global.tw_toast_timer = 240; }
		}
	}
	if (global.tw_sleigh_p > 1)
	{
		global.tw_sleigh_p = -1;
		// 12-24: chat called him (and may have paid) but he found no place, usually the overworld: he still owes the present
		if (global.tw_sleigh_chat && global.tw_sleigh_gift && !global.tw_sleigh_dropped && !_no_help) { global.tw_sleigh_owed = 1; global.tw_sleigh_owed_t = 0; }
	}
}

/// @description  tw_sleigh_owed_tick(menu open) -- the present a !sleigh could not drop lands 1.5 s into the next side-view room
function tw_sleigh_owed_tick(_menu) {
	if (!variable_global_exists("tw_sleigh_owed") || global.tw_sleigh_owed <= 0) return;
	if (!tw_xmas() || !global.tw_sleigh_on) { global.tw_sleigh_owed = 0; return; }
	if (_menu || !instance_exists(g)) return;
	if (g.room_type != "A" || !instance_exists(global.pc) || g.ChangeRoom_timer > 0) { global.tw_sleigh_owed_t = 0; return; }
	if (global.pc.is_dead || g.cutscene || g.FallScene_timer) return;
	if ((variable_global_exists("tw_vs_mode") && global.tw_vs_mode) || (variable_global_exists("tw_challenge") && global.tw_challenge)) return;
	if (++global.tw_sleigh_owed_t < 90) return;
	var _pr = tw_present_drop("Santa", "");
	if (string_pos("PRESENT", _pr) == 0) return;
	global.tw_sleigh_owed = 0;
	global.tw_toast = "SANTA -> " + _pr; global.tw_toast_timer = 240;
}

/// @description  tw_present_fits(x, y) -- a 16x32 body at x,y is clear of walls, no wall stands between it and Link,
/// and there is a floor under it (not water, lava, spikes or a pit). One-way floors do not count as walls.
function tw_present_fits(_x, _y) {
	if (_x < 16 || _x > g.rm_w - 32 || _y < 0) return false;
	for (var _r = 2; _r <= 30; _r += 7)
	{
		for (var _c = 1; _c <= 15; _c += 7)
		{
			var _t = collide_solid_type(_x + _c, _y + _r) & $FF;
			if (_t != 0 && _t != TID_ONEWY1) return false;
		}
	}
	var _pcx = global.pc.x, _to = _x + 8, _dir = (_to < _pcx) ? -1 : 1;
	for (var _s = 0; _s <= abs(_to - _pcx); _s += 4)
	{
		var _w = collide_solid_type(_pcx + _s * _dir, global.pc.yt + 12) & $FF;
		if (_w != 0 && _w != TID_ONEWY1) return false;
	}
	for (var _fy = _y + 32; _fy < global.dg_solid_h * 8; _fy += 8)
	{
		var _f = collide_solid_type(_to, _fy) & $FF;
		if (_f == 0) continue;
		return !(_f == TID_SPIKE1 || _f == TID_SPIKE2 || _f == TID_LQUID1 || _f == TID_LQUID2 || _f == TID_LQUID3);
	}
	return false;
}

/// @description  tw_present_spot() -- [x, y] for a present: 40 px in front of Link as before when that is free, else
/// nearer, else behind him, else on him; above his head, or level with him under a low ceiling. undefined = no room.
function tw_present_spot() {
	var _face = (global.pc.xScale < 0) ? -1 : 1;
	var _off  = [40, 32, 24, 16, -40, -32, -24, -16, 0];
	for (var _h = 0; _h < 2; _h++)
	{
		var _y = (_h == 0) ? global.pc.yt - 24 : global.pc.yt - 2;
		for (var _i = 0; _i < array_length(_off); _i++)
		{
			var _x = global.pc.xl + _off[_i] * _face;
			if (tw_present_fits(_x, _y)) return [_x, _y];
		}
	}
	return undefined;
}

/// @description  tw_sleigh_draw() -- Draw GUI End, over the snow, under the toasts. Faces its heading; bobs a little.
function tw_sleigh_draw() {
	if (!variable_global_exists("tw_sleigh_p") || global.tw_sleigh_p < 0) return;
	if (instance_exists(g) && g.gui_state != g.gui_state_NONE) return;
	var _spr = asset_get_index(((current_time div 150) & 1) ? "spr_xmas_sleigh2" : "spr_xmas_sleigh1");
	if (_spr < 0) return;
	var _gw = display_get_gui_width();  if (_gw <= 0) _gw = 480;
	var _gh = display_get_gui_height(); if (_gh <= 0) _gh = 270;
	var _k  = max(1, _gh / 240) * 1.5;
	var _p  = global.tw_sleigh_p, _d = global.tw_sleigh_dir;
	var _m  = sprite_get_width(_spr) * _k; // audit #13: start and end fully off screen whatever the sprite size
	var _x  = (_d > 0) ? (-_m + (_gw + 2 * _m) * _p) : (_gw + _m - (_gw + 2 * _m) * _p);
	var _y  = _gh * 0.21 + 6 * _k * sin(_p * 6 * pi); // under the HUD row (owner's frame 12-16)
	var _tf = gpu_get_tex_filter(); gpu_set_tex_filter(false); /* 12-17: crisp pixels at the GUI scale, like the scaled Link draw */
	draw_sprite_ext(_spr, 0, round(_x), round(_y), _k * _d, _k, 0, c_white, 1);
	gpu_set_tex_filter(_tf);
}

/// @description  tw_xmas_tick() -- per frame from twitch_tick (works with the mod off, like the cameos).
function tw_xmas_tick() {
	if (variable_global_exists("tw_xmas_bells_cd") && global.tw_xmas_bells_cd > 0) global.tw_xmas_bells_cd--;
	tw_sleigh_tick();
	// GameObject init runs the frame after GameObject_create and sets scr_draw from the data table (Moblin_draw,
	// Item_draw), which wiped the present box and the Santa hat. Put the overrides back whenever they are missing.
	with (all)
	{
		if (!variable_instance_exists(id, "scr_draw")) continue;
		if (variable_instance_exists(id, "tw_present") && tw_present > 0)
		{
			tw_present--; // the box opens on the game clock, not the draw clock (Codex 12-16)
			// owner 12-16: a wrapped Moblin threw spears from inside the box -> held with the !freeze lever until it opens
			if (is_ancestor(object_index, Enemy))
			{
				if (variable_instance_exists(id, "behavior")) behavior = 0; // Moblin AI ignores stun_timer; the throw needs behavior && !timer
				if (variable_instance_exists(id, "timer"))    timer    = 8;
				if (variable_instance_exists(id, "hspd"))     hspd     = 0;
			}
			if (scr_draw != tw_present_draw) { tw_present_prev = scr_draw; scr_draw = tw_present_draw; }
		}
		else if (variable_instance_exists(id, "tw_cameo"))
		{
			if (scr_draw != tw_cameo_draw) scr_draw = tw_cameo_draw;
			// owner 12-16: "the Met needs to face / attack the way Link is" -- the Octorok host only turns on its OG counter ticks
			if (tw_cameo == "met" && variable_instance_exists(id, "facing_dir") && instance_exists(global.pc)) facing_dir = dir_to_pc(id);
		}
	}
}

/// @description  tw_xmas_bells() -- a sleigh-bell sting (snd_xmas_bells, if ever imported), at most one per 10 s.
function tw_xmas_bells() {
	if (!tw_xmas()) return;
	if (variable_global_exists("tw_xmas_bells_cd") && global.tw_xmas_bells_cd > 0) return;
	var _s = asset_get_index("snd_xmas_bells");
	if (_s < 0 || !audio_exists(_s)) return;
	global.tw_xmas_bells_cd = 600;
	aud_play_sound(_s);
}

/// @description  tw_outdoors() -- a side-scroll screen under the open sky: a fight from the map, a coloured sky, clouds or stars.
/// Not a palace, a cave or a house. Worked out once a screen.
function tw_outdoors() {
	static _rm = "", _out = false;
	if (g.room_type != "A") { _rm = ""; return false; }
	if (_rm == g.rm_name) return _out;
	_rm = g.rm_name; _out = false;
	if (g.dungeon_num > 0) return _out;
	_out = (rm_get_encounter_types(_rm) != 0) || (val(g.dm_rm[? _rm + dk_BackgroundColor], p.C_BLK1) != p.C_BLK1);
	for (var _i = 0; !_out && _i < ds_list_size(g.dl_niao); _i++)
	{
		var _init = g.dm_rm[? _rm + STR_NIAO + string(_i) + "_init"];
		if (!is_undefined(_init)) { var _n = script_get_name(_init); _out = string_pos("Cloud", _n) > 0 || string_pos("Star", _n) > 0; }
	}
	return _out;
}

/// @description  tw_xmas_snow_draw() -- Draw GUI End, under the toasts. Falling flakes on the overworld, on
/// every screen under the open sky (owner 12-25), on the title and the game over screen; never over a menu. Fades in over 1.5 s and out over 0.75 s.
function tw_xmas_snow_draw() {
	var _want = tw_xmas();
	if (_want)
	{
		var _title = instance_exists(TitleScreen), _go = instance_exists(GameOverScreen);
		var _world = instance_exists(g) && (g.room_type == "C" || tw_outdoors());
		var _menu  = instance_exists(g) && g.gui_state != g.gui_state_NONE;
		_want = (_title || _go || _world || (variable_global_exists("tw_snow_force") && global.tw_snow_force)) && !_menu;
	}
	if (!variable_global_exists("tw_snow_a")) { global.tw_snow_a = 0; global.tw_snow = []; }
	global.tw_snow_a = clamp(global.tw_snow_a + (_want ? 1 / 90 : -1 / 45), 0, 1);
	if (global.tw_snow_a <= 0) return;
	var _gw = display_get_gui_width();  if (_gw <= 0) _gw = 480;
	var _gh = display_get_gui_height(); if (_gh <= 0) _gh = 270;
	var _s  = max(1, _gh / 240);
	var _n  = 70;
	if (!is_array(global.tw_snow) || array_length(global.tw_snow) != _n)
	{
		global.tw_snow = array_create(_n);
		for (var _i = 0; _i < _n; _i++) global.tw_snow[_i] = { x : random(1), y : random(1), v : 0.25 + random(0.45), p : random(2 * pi), z : choose(1, 1, 2) };
	}
	var _pa = draw_get_alpha(), _pc = draw_get_colour();
	draw_set_colour(c_white);
	for (var _i = 0; _i < _n; _i++)
	{
		var _f = global.tw_snow[_i];
		_f.y += _f.v / 240;                     // a flake takes 6-16 s to cross the screen
		_f.p += 0.03;
		if (_f.y > 1.02) { _f.y = -0.02; _f.x = random(1); }
		var _px = (_f.x + 0.015 * sin(_f.p)) * _gw, _py = _f.y * _gh, _d = _f.z * _s;
		draw_set_alpha(global.tw_snow_a * (_f.z == 2 ? 0.9 : 0.6));
		draw_rectangle(_px, _py, _px + _d, _py + _d, false);
	}
	draw_set_alpha(_pa); draw_set_colour(_pc);
}

/// @description  tw_present_drop(who, arg) -- !present: a wrapped box in front of Link that opens (75 frames) into a
/// P-bag (300-1000), a magic jar, a fairy or an extra life. 1 in present_coal_1in (default 4) is coal: a Santa
/// Moblin. "!present coal" forces coal. Returns the toast tail.
function tw_present_drop(_who, _arg = "") {
	if (!instance_exists(global.pc) || !instance_exists(g)) return "no Link to give it to";
	var _spot = tw_present_spot(); // 12-24: it used to land 40 px ahead whatever was there: inside a wall, over a pit
	if (is_undefined(_spot)) return "no room for a present here";
	var _x = _spot[0], _y = _spot[1];
	var _n1 = variable_global_exists("tw_present_coal_1in") ? global.tw_present_coal_1in : 4;
	var _s0 = variable_global_exists("tw_roll_s") ? global.tw_roll_s : 0; /* 12-30, for the log: Santa's generator before this present */
	var _cr = (_n1 > 0) ? tw_roll(_n1) : -1; /* 12-30: Santa's own generator (tw_roll), no longer the game's irandom() */
	var _coal = (string_lower(tw_trim(string(_arg))) == "coal") || (_cr == 0);
	if (global.tw_help_only) _coal = false; // 12-24 HELPERS ONLY: no Moblin in the box
	if (g.town_num > 0 || instance_exists(Boss)) _coal = false; // audit #3: no Moblin in a town or a boss room, the box is a real gift there
	var _id = noone, _what = "", _r = -1;
	if (_coal)
	{
		_id = GameObject_create(_x, _y, MoblA, 1); _what = tw_pick_main(["COAL! a Santa Moblin", "COAL. naughty."]);
		if (_id != noone && instance_exists(_id)) { _id.tw_cameo = "santa"; _id.scr_draw = tw_cameo_draw; }
	}
	else
	{
		_r = tw_roll(100);
		if (_r < 40)      { _id = GameObject_create(_x, _y, ItmF0, 6 + tw_roll(5)); _what = tw_pick_main(["a P-bag", "a P-bag. no socks"]); }
		else if (_r < 70) { _id = GameObject_create(_x, _y, ItmE0, 1); _what = tw_pick_main(["a magic jar", "a magic jar. regifted."]); }
		else if (_r < 90) { _id = GameObject_create(_x, _y, ReFaA, 1); _what = tw_pick_main(["a fairy", "a fairy. batteries not included."]); }
		else              { _id = GameObject_create(_x, _y, ItmG0, 1); _what = tw_pick_main(["an extra life", "an extra life. do not return it.", "an extra life. he needed it."]); }
	}
	if (dev_avail()) tw_present_log(_who, _s0, _cr, _coal, _r, _what, (_id != noone && instance_exists(_id))); /* 12-30: dev tools only, never for players */
	if (_id == noone || !instance_exists(_id)) return "no room for a present here";
	_id.tw_present      = 75;
	_id.tw_present_prev = variable_instance_exists(_id, "scr_draw") ? _id.scr_draw : undefined;
	_id.scr_draw        = tw_present_draw;
	tw_xmas_bells();
	return "PRESENT! " + _what;
}

/// @description  tw_roll(n) -- a whole number 0..n-1 for Santa's presents, from a generator of its own.
/// 12-30 (owner: nine presents in one palace, nine red jars): the game's generator starts from the same seed at
/// every launch and every file start, and thunderbolt_draw / Rando_reshuffle_enemies used to wind it back to
/// that start, so a present could come out the same time after time (the self-test logged the same present 47
/// runs in a row). This one starts from the clock at the first present and nothing else reads or sets it.
function tw_roll(_n) {
	if (!variable_global_exists("tw_roll_s") || global.tw_roll_s < 1)
	{
		global.tw_roll_s = 1 + ((get_timer() + current_time * 7919 + round(date_current_datetime() * 86400)) mod 2147483646);
		repeat (4) global.tw_roll_s = (global.tw_roll_s * 16807) mod 2147483647;
	}
	global.tw_roll_s = (global.tw_roll_s * 16807) mod 2147483647;
	if (_n <= 1) return 0;
	return global.tw_roll_s mod _n;
}

/// @description  tw_present_log(who, seed before, coal roll, coal, table roll, what, made) -- one line per present
/// in santa_log.txt (save folder) and in the debug output. Called only with the dev tools unlocked (dev_avail).
function tw_present_log(_who, _s0, _cr, _coal, _r, _what, _ok) {
	var _line = date_datetime_string(date_current_datetime()) + " | " + string(_who)
		+ " | room=" + string(g.rm_name) + " palace=" + string(g.dungeon_num)
		+ " | santa seed before=" + string(_s0) + " after=" + string(variable_global_exists("tw_roll_s") ? global.tw_roll_s : 0)
		+ " | game seed=" + string(random_get_seed())
		+ " | coal roll=" + string(_cr) + " coal=" + string(_coal)
		+ " | table roll=" + string(_r)
		+ " | " + (_ok ? "DROPPED: " : "NOT MADE: ") + string(_what);
	show_debug_message("[SANTA] " + _line);
	var _f = file_text_open_append(working_directory + "santa_log.txt");
	if (_f >= 0) { file_text_write_string(_f, _line); file_text_writeln(_f); file_text_close(_f); }
}

/// @description  tw_present_draw() -- scr_draw of a present: the box for 75 frames (wobbles before it opens), then
/// the thing inside draws itself again.
function tw_present_draw() {
	if (!variable_instance_exists(id, "tw_present") || tw_present <= 0)
	{
		scr_draw = variable_instance_exists(id, "tw_present_prev") ? tw_present_prev : undefined;
		if (!is_undefined(scr_draw)) script_execute(scr_draw);
		else if (can_draw_self) GameObject_draw_1a(sprite, palidx);
		exit;
	}
	if (!can_draw_self) exit; // the timer runs in tw_xmas_tick (Step), not here (Codex 12-16)
	var _spr = asset_get_index("spr_xmas_present");
	if (_spr < 0) { tw_present = 0; exit; }
	var _wob = (tw_present < 20 && ((tw_present div 3) & 1)) ? 1 : 0;
	draw_sprite_(_spr, 0, drawX + _wob, drawY, 0, 1, 1, tw_xmas_dim(), 1);
}

// ─── 12-09 CAMEO MOBS ───────────────────────────────────────────────────────────
// Owner 12-09: "the cameo mobs ... epic, again toggleable ... cv and mega man sound good as a
// first go". A cameo is an existing enemy wearing another game's sprite: the Medusa Head is a
// Ra (it already parks off-screen and flies in on a sine wave, which IS a Medusa Head), the Met
// is an Octorok (sits, hops, pops up to spit). Movement, damage, HP and XP stay the game's own;
// only the draw is replaced (scr_draw), with the NES colours drawn as ripped (palette index 0).

/// @description  tw_cameo_set() -- "cv" / "mm" / "" from the track that is playing (asset name prefix).
function tw_cameo_set(_force = "") {
	if (!variable_global_exists("tw_np_last")) return "";
	var _n = string(global.tw_np_last);
	// 12-19 (12-18 VOD 3:46, 3:51 owner: "Mega Man Met spawning when CV music is on"): tw_np_last is the last
	// track ANNOUNCED, and a track that never announced left it stale. Ask the live music instance first.
	if (instance_exists(Audio) && Audio.mus_rm_inst && audio_exists(Audio.mus_rm_inst) && audio_is_playing(Audio.mus_rm_inst))
		_n = audio_get_name(Audio.mus_rm_inst);
	if (_force != "") _n = _force; // self-test: judge a named track
	if (string_pos("mus_CV", _n) == 1 || string_pos("mus_Castlevania", _n) == 1 || string_pos("mus_SCV", _n) == 1) return "cv";
	// 12-16 owner: "disable mega man stuff for now till I see it" -- Met only when cameo_met=1 (config key, default off)
	if (string_pos("mus_MM", _n) == 1 || string_pos("mus_Mega_Man", _n) == 1 || string_pos("mus_MegaMan", _n) == 1)
		return (variable_global_exists("tw_cameo_met") && global.tw_cameo_met) ? "mm" : "";
	// 12-18 owner: the stand-alone Santa Moblin cameo "appears out of thin air for no reason" -- removed.
	// Santa Moblins now only come out of Santa's presents (coal, tw_present_drop).
	return "";
}

/// @description  tw_cameo_tick() -- called from twitch_tick every frame. Live battle screens only:
/// never in a town, at a boss, in a cutscene or a transition. First cameo 8-15 s into a room, then
/// one every 20-35 s; at most 2 alive at once and 3 per room, so it stays a guest appearance.
function tw_cameo_tick() {
	if (!variable_global_exists("tw_cameo") || !global.tw_cameo) return;
	if (!instance_exists(g) || !instance_exists(global.pc)) { global.tw_cameo_timer = -1; return; }
	if (g.ChangeRoom_timer > 0) { global.tw_cameo_timer = -1; global.tw_cameo_room_n = 0; return; }
	if (g.room_type != "A" || g.gui_state != g.gui_state_NONE || g.cutscene || g.FallScene_timer) return;
	var _set = tw_cameo_set();
	if (_set == "" || g.town_num > 0 || instance_exists(Boss) || global.pc.is_dead) { global.tw_cameo_timer = -1; return; }
	if (global.tw_cameo_timer < 0) global.tw_cameo_timer = (8 + irandom(7)) * 60;
	global.tw_cameo_timer--;
	if (global.tw_cameo_timer > 0) return;
	global.tw_cameo_timer = (20 + irandom(15)) * 60;
	if (global.tw_cameo_room_n >= 3) return;
	if (_set == "santa" && global.tw_cameo_room_n >= 1) return; // Santa Moblin: one a room
	var _alive = 0;
	with (Enemy) { if (variable_instance_exists(id, "tw_cameo")) _alive++; }
	if (_alive >= 2) return;
	tw_cameo_spawn(_set);
}

/// @description  tw_cameo_spawn(set, allow_new) -- one cameo now. Returns the instance or noone.
/// 12-29 owner (12-18 VOD): "the Mega Man guys' spawning is poor": a Met popping up in front of Link out of thin
/// air. Better: it REPLACES a mob that is already in the room where that mob works. The Met is an Octorok in all
/// but looks (ground, shoots at Link), so the Met now takes over an Octorok the room already has; a room without
/// an Octorok gets no Met. allow_new=true keeps the old create-one path for the self-test.
function tw_cameo_spawn(_set, _allow_new = false) {
	if (!instance_exists(global.pc)) return noone;
	var _id = noone, _kind = "", _took = false;
	if (_set == "cv")
	{
		// created outside the view: Ra_update re-parks it at the screen edge ahead of Link and sends it across
		_id = GameObject_create(viewXL() - 48, global.pc.yt - $20, Ra__A, 1);
		_kind = "medusa";
	}
	else if (_set == "mm")
	{
		var _best = noone, _bd = 1000000;
		with (Octorok01)
		{
			if (variable_instance_exists(id, "tw_cameo")) continue;
			if (variable_instance_exists(id, "is_dead") && is_dead) continue;
			var _d = abs(x - global.pc.x);
			if (_d < _bd) { _bd = _d; _best = id; }
		}
		if (_best != noone) { _id = _best; _took = true; }
		else if (_allow_new)
		{
			var _face = (global.pc.xScale < 0) ? -1 : 1;
			_id = GameObject_create(clamp(global.pc.xl + 72 * _face, 16, g.rm_w - 32), global.pc.yt, Octorok01, 1);
		}
		_kind = "met";
	}
	else if (_set == "santa")
	{
		var _sf = (global.pc.xScale < 0) ? -1 : 1;
		_id = GameObject_create(clamp(global.pc.xl + 96 * _sf, 16, g.rm_w - 32), global.pc.yt, MoblA, 1);
		_kind = "santa";
	}
	if (_id == noone || !instance_exists(_id)) return noone;
	_id.tw_cameo   = _kind;
	if (!_took) _id.tw_spawned = true; /* same tag as a chat spawn; a taken-over room mob keeps its own tag */
	_id.scr_draw   = tw_cameo_draw;
	global.tw_cameo_room_n++;
	return _id;
}

/// @description  tw_cameo_draw() -- scr_draw of a cameo instance (runs in its scope, from GameObject_draw).
function tw_cameo_draw() {
	if (!can_draw_self) exit;
	if (variable_instance_exists(id, "stun_timer") && stun_timer && (current_time div 50) & 1) exit; // hit flash
	var _name = "", _yo = 0;
	if (tw_cameo == "santa" && tw_xmas()) // audit #11: a guest that outlives the season keeps the Moblin, loses the hat
	{
		// a Moblin in a Santa hat: its own sprite, then the hat on the top of the head (16x32, origin 8,16; head top at y 0)
		if (variable_instance_exists(id, "spear_spr1")) Moblin_draw(); else GameObject_draw_1a(sprite, palidx);
		var _hat = asset_get_index("spr_xmas_hat");
		if (_hat >= 0 && sprite_exists(sprite))
		{
			// owner 12-16: "his head still shows over it" -- anchor to the drawn sprite's top edge, not a guessed offset
			var _hcx = drawX + (sprite_get_width(sprite) * 0.5 - sprite_get_xoffset(sprite)) * xScale;
			var _hty = drawY - sprite_get_yoffset(sprite) * yScale + 3;
			draw_sprite_(_hat, 0, round(_hcx), round(_hty), 0, xScale, 1, tw_xmas_dim(), 1);
		}
		exit;
	}
	if (tw_cameo == "santa") /* 12-24: without the hat he fell through to the Met sprite below */
	{
		if (variable_instance_exists(id, "spear_spr1")) Moblin_draw(); else GameObject_draw_1a(sprite, palidx);
		exit;
	}
	if (tw_cameo == "medusa")
	{   _name = ((current_time div 180) & 1) ? "spr_cameo_medusa2" : "spr_cameo_medusa1";  }
	else
	{
		// up while the Octorok shows its spitting frame, peeking in the air, under the helmet otherwise
		var _up  = ds_exists(dl_sprites, ds_type_list) && ds_list_size(dl_sprites) > 1 && sprite == dl_sprites[| 1];
		var _air = variable_instance_exists(id, "vspd") && vspd != 0;
		_name = _up ? "spr_cameo_met3" : (_air ? "spr_cameo_met2" : "spr_cameo_met1");
		_yo = 8; // the Met sprites stand on their origin; the Octorok box is 16 tall around drawY
	}
	var _spr = asset_get_index(_name);
	if (_spr < 0) { GameObject_draw_1a(sprite, palidx); exit; } // sprites not imported: the plain enemy
	var _xs = xScale;
	if (tw_cameo == "met" && variable_instance_exists(id, "facing_dir")) _xs = (facing_dir < 0) ? -abs(xScale) : abs(xScale); // the Octorok never writes xScale
	if (tw_cameo == "medusa")
	{
		// owner 12-16: the Medusa sprite faces LEFT natively and the host faces Link, not its heading -> face the heading
		var _left = variable_instance_exists(id, "hspd") ? ((hspd & $80) != 0) : (xScale < 0);
		_xs = _left ? abs(xScale) : -abs(xScale);
	}
	draw_sprite_(_spr, 0, drawX, drawY + _yo, 0, _xs, yScale);
}
