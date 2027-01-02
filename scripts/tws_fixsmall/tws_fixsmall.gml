/// @description  tws_fixsmall() -- self-test checks for the 2.1.19 small fixes. True = this frame is ours.
// Runs inside "full" (all groups but "quit") between the feature checks and the zones.
// Alone: flag text "fix" (all but quit) or "fix_spawn", "fix_sweep", "fix_menu", "fix_chat",
// "fix_halloween", "fix_pad", "fix_nm", "fix_quit".
function tws_hook(_n) {
	return variable_global_exists(_n) && variable_global_get(_n);
}

function tws_fixsmall() {
	global.tws_esc = false; global.tws_combo = false; // one frame each, see tws_hook
	var _m = global.tw_selftest_mode;
	if (!variable_global_exists("tws_fx"))
	{
		if (global.tws_phase != "zone_start") return false;
		var _all = ["spawn", "sweep", "menu", "chat", "halloween", "pad", "nm"];
		var _list = [];
		if (_m == "full" || _m == "" || _m == "fix") _list = _all;
		else if (string_pos("fix_", _m) == 1) _list = [string_delete(_m, 1, 4)];
		else return false;
		global.tws_fx = { list: _list, gi: 0, step: 0, t: 0, done: false, ds: global.tws_death_stage };
		global.tws_phase = "fixsmall";
	}
	var _s = global.tws_fx;
	if (_s.done) return false;
	global.tws_phase = "fixsmall";
	global.tws_prog = 0;
	_s.t++;
	if (_s.gi >= array_length(_s.list))
	{
		_s.done = true;
		global.tws_death_stage = _s.ds;
		if (_m != "full" && _m != "") { tws_finish("fixsmall only"); return true; }
		tws_go("zone_start");
		return true;
	}
	// a step that never ends is a failure, not a hang
	if (_s.t > 2400) { tws_log("FAIL  [fix]  group " + _s.list[_s.gi] + " stuck in step " + string(_s.step)); tws_fx_next(_s); return true; }
	var _done = false;
	switch (_s.list[_s.gi])
	{
		case "spawn":     _done = tws_fx_spawn(_s);     break;
		case "sweep":     _done = tws_fx_sweep(_s);     break;
		case "menu":      _done = tws_fx_menu(_s);      break;
		case "chat":      _done = tws_fx_chat(_s);      break;
		case "halloween": _done = tws_fx_halloween(_s); break;
		case "pad":       _done = tws_fx_pad(_s);       break;
		case "nm":        _done = tws_fx_nm(_s);        break;
		case "quit":      _done = tws_fx_quit(_s);      break;
		default:          tws_log("FAIL  [fix]  no group " + _s.list[_s.gi]); _done = true;
	}
	if (_done) tws_fx_next(_s);
	return true;
}

function tws_fx_next(_s) {
	_s.gi++; _s.step = 0; _s.t = 0;
}

function tws_fx_step(_s, _step) {
	_s.step = _step; _s.t = 0;
}

/// steps 0/1 of most groups: warp to a town street and wait until it plays. True once there.
function tws_fx_room(_s, _room) {
	if (_s.step == 0) { tws_warp(_room); tws_fx_step(_s, 1); return false; }
	return (_s.t > 60 && tws_live());
}

/// true when the enemy's data table has a row for this version
function tws_fx_has(_obj, _v) {
	return !is_undefined(g.dm_go_prop[? object_get_name(_obj) + hex_str(_v) + STR_HP]);
}

function tws_fx_clear() {
	with (all) { if (variable_instance_exists(id, "tw_spawned") && tw_spawned) instance_destroy(); }
	tw_effects_clear_all(false);
	global.tw_swarm_queue = [];
	if (variable_global_exists("tw_prison")) tw_prison_end();
	if (instance_exists(f)) adjust_stat(9999, 9999);
}

// ---- 1: every version of every spawn row, then every "vN" chat can type ------------------------
function tws_fx_spawn(_s) {
	if (_s.step < 2)
	{
		if (!tws_fx_room(_s, "_TownA_6A")) return false;
		tws_log("---- fix 1: spawn table, every version in the data");
		var _tb = tw_spawn_table(), _all = [], _last = [], _rows = [];
		for (var _r = 0; _r < array_length(_tb); _r++)
		{
			var _n = 0;
			for (var _v = 1; _v <= _tb[_r][1]; _v++)
			{
				if (!tws_fx_has(_tb[_r][0], _v)) continue;
				_n++;
				array_push((_tb[_r][2] == "bot") ? _last : _all, [_tb[_r][2], _tb[_r][0], _v]);
			}
			if (_tb[_r][2] != "bot") array_push(_rows, _tb[_r][2]); /* bot comes last, added below */
		}
		_s.vers = array_concat(_all, _last); // bot last: on the old code bot v3 stops the game
		_s.rows = array_concat(_rows, ["bot"]);
		_s.i = 0; _s.ri = 0; _s.bad = ""; _s.made = 0; _s.sent = 0;
		tws_fx_step(_s, 3); // the chat words first, then the raw creates
		return false;
	}
	if (_s.step == 3) // "!spawn <name> <word>", one call per frame
	{
		static _words = ["v1", "v2", "v3", "v4", "v5", "v6", "v7", "v8", "v9", "v0", "v99", "red", "blue", "",
			"0", "-1", "9", "1.5", "99999999999999999999", "banana", "🎉"];
		if (_s.ri >= array_length(_s.rows))
		{
			tws_feat("every version chat can type exists in the enemy's data (" + string(_s.sent) + " spawn lines)", _s.bad == "", (_s.bad == "") ? "all exist" : "missing:" + _s.bad);
			_s.ri = 0; _s.bad = "";
			tws_fx_step(_s, 4);
			return false;
		}
		var _name = _s.rows[_s.ri], _wi = (_s.t - 1) div 3;
		if (_wi >= array_length(_words)) { _s.ri++; _s.t = 0; return false; }
		if ((_s.t - 1) mod 3 == 0)
		{
			var _arg = _name + ((_words[_wi] == "") ? "" : " " + _words[_wi]);
			tws_log("   send !spawn " + _arg);
			global.tw_toast = "";
			twitch_apply("spawn", _arg, "tstspawn", 0);
			_s.sent++;
		}
		else if ((_s.t - 1) mod 3 == 2)
		{
			var _row = tw_spawn_row(_name);
			with (all)
			{
				if (variable_instance_exists(id, "tw_spawned") && tw_spawned && object_index == _row[0] && !tws_fx_has(object_index, ver))
				{   var _tag = " " + _row[2] + "/" + hex_str(ver); if (string_pos(_tag, _s.bad) == 0) _s.bad += _tag; }
			}
			tws_fx_clear();
		}
		return false;
	}
	if (_s.step == 4) // every version in the data: create, let it run and draw, remove
	{
		if (_s.i >= array_length(_s.vers))
		{
			tws_feat("spawn table: every data version creates, runs and draws", _s.bad == "", string(_s.made) + " of " + string(array_length(_s.vers)) + " versions" + _s.bad);
			tws_fx_step(_s, 5);
			return false;
		}
		var _e = _s.vers[_s.i];
		if (_s.t == 1)
		{
			tws_log("   create " + _e[0] + " v" + hex_str(_e[2]));
			var _id = GameObject_create(global.pc.xl + 48, global.pc.yt, _e[1], _e[2]);
			if (_id != noone && instance_exists(_id)) { _s.made++; _id.tw_spawned = true; } else _s.bad += "  not created: " + _e[0] + " " + hex_str(_e[2]);
		}
		else if (_s.t >= 12) { tws_fx_clear(); _s.i++; _s.t = 0; }
		return false;
	}
	// random, swarm and prison waves pick their own version
	if (_s.step == 5) { _s.k = 0; _s.bad = ""; _s.seen = 0; tws_fx_step(_s, 6); return false; }
	if (_s.step == 6)
	{
		if (_s.t == 1) { twitch_apply((_s.k mod 3 == 0) ? "swarm" : "spawn", (_s.k mod 3 == 0) ? "6" : "random 6", "tstspawn", 0); }
		else if (_s.t >= 3)
		{
			with (all)
			{
				if (variable_instance_exists(id, "tw_spawned") && tw_spawned && is_ancestor(object_index, Enemy))
				{   _s.seen++; if (!tws_fx_has(object_index, ver)) _s.bad += " " + object_get_name(object_index) + "/" + hex_str(ver); }
			}
			tws_fx_clear(); _s.k++; _s.t = 0;
			if (_s.k >= 90) { tws_feat("random and swarm spawns only use versions that exist", _s.bad == "", string(_s.seen) + " mobs" + _s.bad); tws_fx_step(_s, 7); }
		}
		return false;
	}
	if (_s.step == 7) { _s.k = 0; _s.bad = ""; _s.seen = 0; tws_fx_step(_s, 8); return false; }
	// every version chat can reach, spawned by chat and left alive for 3 s: it must show on screen, the game must live
	if (_s.step == 9)
	{
		var _tb2 = tw_spawn_table();
		_s.q = [];
		for (var _r2 = 0; _r2 < array_length(_tb2); _r2++)
		{
			var _vl = tw_spawn_vers(_tb2[_r2][0], _tb2[_r2][1]);
			for (var _n2 = 0; _n2 < array_length(_vl); _n2++) array_push(_s.q, [_tb2[_r2][2], _tb2[_r2][0], _n2 + 1, _vl[_n2]]);
		}
		_s.i = 0; _s.bad = ""; _s.kbad = ""; _s.named = ""; _s.nk = 0; _s.wait = true;
		tws_warp("_TownA_6A");
		tws_fx_step(_s, 10);
		return false;
	}
	if (_s.step == 10)
	{
		if (_s.wait)
		{
			if (_s.t > 60 && tws_live()) { _s.wait = false; _s.rm = room; _s.t = 0; }
			return false;
		}
		if (_s.i >= array_length(_s.q))
		{
			tws_feat("chat spawn: every enemy and version shows on screen and the game runs 3 s with it", _s.bad == "", string(array_length(_s.q)) + " spawns" + _s.bad);
			tws_feat("chat spawn: every enemy dies the way a sword kill does it and the game goes on", _s.kbad == "",
			         string(_s.nk) + " killed" + _s.kbad + ((_s.named == "") ? "" : "; named, not failed:" + _s.named));
			return true;
		}
		var _m = _s.q[_s.i];
		if (_s.t == 1)
		{
			_s.on = 0; _s.got = false; _s.kt = 0; _s.dead = [];
			tws_log("   send !spawn " + _m[0] + " v" + string(_m[2]));
			twitch_apply("spawn", _m[0] + " v" + string(_m[2]), "tstspawn", 0);
		}
		global.pc.iframes_timer = max(global.pc.iframes_timer, 30); // Link must outlive the whole list
		var _here = false, _in = false;
		with (all)
		{
			if (variable_instance_exists(id, "tw_spawned") && tw_spawned && object_index == _m[1])
			{
				_here = true;
				if (visible && x > viewXL() - 16 && x < viewXL() + viewW() + 16 && y > viewYT() - 16 && y < viewYT() + viewH() + 16) _in = true;
			}
		}
		// kills pay XP: no level-up menu in the middle of the list
		f.xp = 0; f.xpPending = 0;
		if (g.gui_state == g.gui_state_LEVEL_UP) g.gui_state = g.gui_state_NONE;
		if (_s.t <= 180 && _here) _s.got = true;
		if (_s.t <= 180 && _in) _s.on++;
		if (_s.t == 90) tws_shot("spawn_" + _m[0] + "_v" + string(_m[2]));
		var _tag = _m[0] + " v" + string(_m[2]);
		if (_s.t == 180)
		{
			tws_log("   " + _tag + " (data " + hex_str(_m[3]) + "): on screen " + string(_s.on) + " of 180 frames");
			if (!_s.got || _s.on == 0) _s.bad += " " + _m[0] + "/v" + string(_m[2]) + (_s.got ? " never on screen" : " not spawned");
		}
		var _done = false;
		// then kill it through damage_gob(), the call a sword hit makes; one that is not in its normal state gets 2 s more
		if (_s.t > 180 && _s.kt == 0)
		{
			var _live = [], _busy = false;
			with (all)
			{
				if (variable_instance_exists(id, "tw_spawned") && tw_spawned && object_index == _m[1])
				{
					array_push(_live, id);
					if (state != state_NORMAL) _busy = true;
				}
			}
			if (_busy && _s.t < 300) return false;
			if (array_length(_live) == 0)
			{
				tws_log("   " + _tag + " killed: nothing left to kill");
				_s.named += " " + _tag + " (gone by itself before the kill)";
				_done = true;
			}
			else
			{
				_s.before = [];
				with (Enemy) array_push(_s.before, id);
			}
			for (var _k = 0; _k < array_length(_live); _k++)
			{
				with (_live[_k])
				{
					// the same bits GOB_body_collide_pc_sword reads: can any sword attack take hp?
					var _hurts = ((react_sword | (react_sword >> 8)) & $FF) & ~(react_sword >> $18);
					if (!_hurts || is_ancestor_(object_index, Item, FaBlA, CrHoA))
					{
						tws_log("   " + _tag + " killed: no, a sword cannot take its hp");
						_s.named += " " + _tag + " (a sword cannot hurt it)";
					}
					else
					{
						if (state == state_NORMAL) damage_gob(id, max(hp, 0), false);
						if (state == state_EXPLODE && hp <= 0) { array_push(_s.dead, id); _s.nk++; }
						else
						{
							tws_log("   " + _tag + " killed: NOT marked defeated, state " + hex_str(state) + " hp " + string(hp));
							_s.kbad += " " + _m[0] + "/v" + string(_m[2]);
						}
					}
				}
			}
			if (array_length(_s.dead) > 0) _s.kt = _s.t;
			else _done = true;
		}
		// 90 frames of death effect, drop and whatever takes its place
		else if (_s.kt > 0 && _s.t >= _s.kt + 90)
		{
			var _new = "";
			with (Enemy)
			{
				if (!array_contains(_s.before, id)) { _new += " " + object_get_name(object_index); tw_spawned = true; }
			}
			var _left = "";
			for (var _d = 0; _d < array_length(_s.dead); _d++)
			{
				var _id = _s.dead[_d];
				if (instance_exists(_id) && _id.state != 0 && _id.state != _id.state_DROP) _left += " state " + hex_str(_id.state);
			}
			var _how = (_new != "") ? "replaced by" + _new : ((_left != "") ? "still there," + _left : "gone");
			tws_log("   " + _tag + " killed: " + _how);
			if (_left != "") _s.named += " " + _tag + " (still there after 90 frames)";
			tws_shot("killed_" + _m[0] + "_v" + string(_m[2]));
			_done = true;
		}
		if (_done)
		{
			tws_fx_clear(); g.gui_state = g.gui_state_NONE;
			_s.i++; _s.t = 0;
			if (room != _s.rm) { tws_log("   room changed, warping back"); tws_warp("_TownA_6A"); _s.wait = true; }
		}
		return false;
	}
	// prison: run the three waves with the ticker the game itself uses
	if (_s.t == 1) { global.tw_prison = { rm: room, wave: 0, ids: [], wave_frames: 0, gap: 0 }; global.tw_prison_on = true; }
	var _p = global.tw_prison;
	if (is_struct(_p)) { _p.gap = 0; _p.wave_frames = 999999; tw_prison_step(); }
	with (all)
	{
		if (variable_instance_exists(id, "tw_spawned") && tw_spawned && is_ancestor(object_index, Enemy))
		{   _s.seen++; if (!tws_fx_has(object_index, ver)) _s.bad += " " + object_get_name(object_index) + "/" + hex_str(ver); }
	}
	var _over = !is_struct(_p) || _p.wave >= 3;
	with (all) { if (variable_instance_exists(id, "tw_spawned") && tw_spawned) instance_destroy(); }
	if (_over)
	{
		tws_fx_clear(); _s.k++; _s.t = 0;
		if (_s.k >= 40)
		{
			tws_feat("prison waves only use versions that exist", _s.bad == "", string(_s.seen) + " mobs in " + string(_s.k) + " prisons" + _s.bad);
			if (global.tw_selftest_mode != "fix_spawn") return true;
			tws_fx_step(_s, 9);
		}
	}
	return false;
}

// ---- every chat command with odd arguments, straight into twitch_apply -------------------------
function tws_fx_sweep(_s) {
	static _extra = ["ache", "bird", "bubbles", "clearscreen", "dair", "darknut", "eye", "eyeball", "fokker", "gori", "iron", "ironknuckles", "knight",
		"lizalfos", "lizard", "mob", "mobl", "octo", "rock", "rockthrower", "skeleton", "slime", "slimes", "spider", "stal", "wiz", "wizzrobe",
		"snd_kahn_laugh1", "span", "conuse", "confiuse", "filp", "speeed", "huge", "big", "araise", "arize", "rise", "rooted", "roots",
		"treasurechest", "treasure", "freeshit", "magicalsurprise", "surprise", "blackout", "heylissen", "heylistin", "listen", "kahn", "shaokahn",
		"shaokhan", "tiny", "small", "restore", "suggestion", "smith", "poson", "posion", "mana", "up", "rupees", "rupeesteal", "xpsteal", "xp",
		"taxes", "doubledamage", "dmg2", "damageup", "beefup", "beefy", "roid", "roids", "slimerain", "apocalypse", "rusty", "rusted", "cantstop",
		"fidget", "tot", "trick", "treat", "knock", "trickortreet", "boo", "spook", "spooky", "haunted", "bleed", "hunger", "cmds", "commands",
		"howto", "howtoplay", "entangle", "quantum", "qe", "confuseall", "disorientate", "flippalace", "nomercy", "noreprieve", "freezelink",
		"hold", "statis", "stais", "balance", "point", "mypoints", "invisible", "invis", "ghosts", "drop", "block", "squash", "reroll",
		"reshuffleenemies", "enemyreshuffle", "reshuffler", "poll", "votes", "leaderboard", "leaders", "rich", "richest", "killers", "blame",
		"deaths", "killcount", "hunt", "blobs", "owmobs", "overworldmobs", "ow", "jail", "lockdown", "warp", "teleport", "tp", "boulders", "rocks",
		"all", "anticlaus", "antiklaus", "christmasmetal", "crouch", "crouchstab", "darksanta", "down", "downstab", "downthrust", "dr", "drmario", "dstab",
		"duck", "duckstab", "everything", "evilsanta", "highstab", "lowstab", "magic", "mario2", "mariobros2", "mega2", "metalchristmas", "metalxmas", "mm2",
		"smb2", "snd_kahn_best", "snd_kahn_bow2me", "snd_kahn_feelpower", "snd_kahn_fool", "snd_kahn_laugh2", "snd_kahn_neverwin", "snd_kahn_nuthin",
		"snd_kahn_willdie", "stab", "supermario2", "sword", "thrust", "upstab", "upthrust", "ustab", "xmasmetal",
		"roadblock", "rockwall", "slap", "catslaps", "cat_slap", "flash", "flashbag", "flash_bang", "nice", "save", "calc", "close", "ok", "fake", "ty"];
	static _args = ["", "0", "-1", "9", "v0", "v3", "v9", "1.5", "99999999999999999999", "banana", "🎉"];
	if (_s.step < 2)
	{
		if (!tws_fx_room(_s, "_TownA_6A")) return false;
		_s.verbs = array_concat(tw_verb_all(), _extra);
		_s.vi = 0; _s.ai = 0; _s.sent = 0;
		_s.keep = { vs: variable_global_exists("tw_vs_mode") && global.tw_vs_mode, ch: variable_global_exists("tw_challenge") && global.tw_challenge,
		            hw: global.tw_halloween_force };
		tws_log("---- every chat command x odd arguments, " + string(array_length(_s.verbs)) + " names x " + string(array_length(_args)) + " arguments");
		tws_fx_step(_s, 3);
		return false;
	}
	if (_s.step == 3)
	{
		if (_s.vi >= array_length(_s.verbs))
		{
			tws_feat("every chat command took every odd argument without stopping the game", true, string(_s.sent) + " calls, " + string(array_length(_s.verbs)) + " names");
			global.tw_halloween_force = _s.keep.hw;
			_s.li = 0; _s.tts = variable_global_exists("tts_on") && global.tts_on; _s.cd = global.tw_irc_cooldown_frames; _s.hb = global.home_build;
			tws_fx_step(_s, 5);
			return false;
		}
		var _v = _s.verbs[_s.vi];
		global.tw_halloween_force = 1; // so the two Halloween verbs do their work
		tws_log("   send !" + _v + " [" + _args[_s.ai] + "]");
		twitch_apply(_v, _args[_s.ai], "tst" + string(_s.sent), 0);
		_s.sent++; _s.ai++; _s.t = 0;
		if (_s.ai >= array_length(_args)) { _s.ai = 0; tws_fx_step(_s, 4); }
		return false;
	}
	// whole chat lines: what only the line parser knows (!say, !ignore, !z2..., glued numbers), viewer and mod
	if (_s.step == 5)
	{
		static _cmds = ["say", "z2say", "bug", "shutup", "ttsstop", "z2shutup", "ignore", "mute", "unignore", "unmute",
			"z2spawn", "spawn4", "hurt99999999999999999999", "z2bet", "!", "vote"]; // vote last: a running one eats chat
		var _na = array_length(_args), _total = array_length(_cmds) * _na * 2;
		global.tts_on = false; global.tw_irc_cooldown_frames = 0; // no voice from a test game
		global.home_build = false; // and !bug writes and sends no report
		if (_s.li >= _total)
		{
			global.tts_on = _s.tts; global.tw_irc_cooldown_frames = _s.cd; global.home_build = _s.hb;
			tws_feat("every odd chat line went through the line parser without stopping the game", true, string(_total) + " lines");
			tws_fx_clear();
			return true;
		}
		var _a = _args[(_s.li div 2) mod _na];
		var _line = (((_s.li mod 2) == 1) ? "@badges=moderator/1 " : "") + ":tstline!tstline@tstline.tmi.twitch.tv PRIVMSG #tst :!"
			+ _cmds[(_s.li div 2) div _na] + ((_a == "") ? "" : " " + _a);
		tws_log("   line " + _line);
		twitch_irc_handle_line(_line);
		tw_ignore_remove("tstline");
		_s.li++;
		if ((_s.li mod 11) == 0) { tws_fx_clear(); g.gui_state = g.gui_state_NONE; }
		return false;
	}
	// between two commands: let the effects run a moment, then put the room back
	if (_s.t == 8)
	{
		tws_fx_clear();
		global.tw_vs_mode = _s.keep.vs; global.tw_challenge = _s.keep.ch;
		if (instance_exists(g)) g.gui_state = g.gui_state_NONE;
	}
	if (_s.t < 12) return false;
	if (!tws_live()) { if (_s.t == 900) { tws_log("   room lost after !" + _s.verbs[_s.vi] + ", warping back"); tws_warp("_TownA_6A"); } return false; }
	_s.vi++;
	tws_fx_step(_s, 3);
	return false;
}

// ---- 5: Esc, then NO, from talk, pause and level-up --------------------------------------------

function tws_fx_menu(_s) {
	static _kinds = ["talk", "pause", "levelup"];
	if (_s.step < 2)
	{
		if (!tws_fx_room(_s, "_TownA_01")) return false;
		tws_log("---- fix 5: quit menu, then NO");
		_s.k = 0; global.tws_death_stage = 9; // harness hands off the level-up menu
		_s.xp = f.xp;
		tws_fx_step(_s, 3);
		return false;
	}
	if (_s.k >= array_length(_kinds)) { f.xp = _s.xp; global.tws_death_stage = _s.ds; return true; }
	var _kind = _kinds[_s.k];
	if (_s.step == 3) // open it
	{
		if (_s.t == 1)
		{
			if (_kind == "talk")
			{
				var _npc = noone;
				with (NPC) { if (_npc == noone) _npc = id; }
				if (_npc == noone) { tws_log("FAIL  [fix]  no townsperson in this room"); _s.k++; tws_fx_step(_s, 3); return false; }
				tws_log("   talking to " + object_get_name(_npc.object_index));
				with (_npc) NPC_activate_dialogue();
			}
			else if (_kind == "pause") global.dev_inject_pause = true;
			else f.xp = f.xpNext;
		}
		if (_s.t == 90) { _s.was = g.gui_state; _s.wasm = g.menu_state; tws_fx_step(_s, 4); }
		return false;
	}
	if (_s.step == 4) // Esc, Esc (= NO)
	{
		if (_s.t == 1 || _s.t == 50) global.tws_esc = true;
		if (_s.t == 45) { _s.mid = g.gui_state; tws_shot("quit_over_" + _kind); }
		if (_s.t == 110)
		{
			tws_feat("quit menu over " + _kind + ", NO: back where it was", _s.was != g.gui_state_NONE && _s.mid == g.gui_state_QUIT_APP && g.gui_state == _s.was,
			         "before " + string(_s.was) + ", menu " + string(_s.mid) + ", after NO " + string(g.gui_state) + ", pc_lock " + string(g.pc_lock));
			_s.n = 0;
			tws_fx_step(_s, 5);
		}
		return false;
	}
	if (_s.step == 5) // finish what was open
	{
		if (g.gui_state == g.gui_state_NONE && !g.pc_lock && _s.t > 30) { tws_fx_step(_s, 6); return false; }
		if (_s.t mod 40 == 1)
		{
			_s.n++;
			if (_kind == "talk") global.tws_attack = true;
			else global.dev_inject_pause = true;
		}
		if (_s.t > 900) tws_fx_step(_s, 6);
		return false;
	}
	if (_s.step == 6) // walk and pause again
	{
		if (_s.t == 1) { _s.x0 = global.pc.x; }
		global.dev_inject_hv = (_s.t < 30) ? $2 : 0;
		if (_s.t == 40) { _s.dx = abs(global.pc.x - _s.x0); global.dev_inject_pause = true; }
		if (_s.t == 130) { _s.p = (g.gui_state == g.gui_state_PAUSE); global.dev_inject_pause = true; }
		if (_s.t == 220)
		{
			tws_feat("after " + _kind + " and NO everything works on (walk, pause, close)", _s.dx > 4 && _s.p && g.gui_state == g.gui_state_NONE,
			         "walked " + string(_s.dx) + " px, pause opened " + string(_s.p) + ", now gui " + string(g.gui_state) + ", pc_lock " + string(g.pc_lock));
			g.gui_state = g.gui_state_NONE; g.pc_lock = 0; g.menu_state = 0;
			_s.k++; tws_fx_step(_s, 7);
		}
		return false;
	}
	if (_s.step == 7) { tws_warp("_TownA_01"); tws_fx_step(_s, 8); return false; }
	if (_s.t > 60 && tws_live()) tws_fx_step(_s, 3);
	return false;
}

// ---- 7: the player's own chat OFF, and no healing under VS CHAT / NO MERCY ---------------------
function tws_fx_cfg(_drop, _add) {
	var _p = working_directory + "twitch_config.txt", _out = "";
	if (file_exists(_p))
	{
		var _fh = file_text_open_read(_p);
		while (!file_text_eof(_fh))
		{
			var _l = tw_trim(file_text_readln(_fh));
			if (_l == "") continue;
			var _keep = true;
			for (var _i = 0; _i < array_length(_drop); _i++) if (string_pos(_drop[_i] + "=", _l) == 1) _keep = false;
			if (_keep) _out += _l + "\r\n";
		}
		file_text_close(_fh);
	}
	for (var _j = 0; _j < array_length(_add); _j++) _out += _add[_j] + "\r\n";
	var _fw = file_text_open_write(_p); file_text_write_string(_fw, _out); file_text_close(_fw);
}

/// load the settings, then the welcome line a (re)connect brings; returns the master switch
function tws_fx_reconnect() {
	global.tw_enabled = false;
	twitch_irc_load_config();
	twitch_irc_handle_line(":tmi.twitch.tv 001 tst :Welcome, GLHF!");
	return global.tw_enabled;
}

function tws_fx_chat(_s) {
	if (!tws_fx_room(_s, "_TownA_6A")) return false;
	tws_log("---- fix 7: the chat switch and the helpers");
	var _drop = ["chat_commands", "rewards"];
	tws_fx_cfg(_drop, []);
	tws_feat("no switch key at all: a connect turns chat commands on, as before", tws_fx_reconnect(), string(global.tw_enabled));
	tws_fx_cfg(_drop, ["rewards=0"]);
	tws_feat("an old rewards=0 line alone changes nothing", tws_fx_reconnect(), string(global.tw_enabled));
	tws_fx_cfg(_drop, []);
	var _om = global.OPTIONS_MENU;
	global.tw_enabled = true;
	with (_om) { menu_state = menu_state_TWITCH; Twitch_cursor = Twitch.REWARDS; timer = 0; timer2 = 0; Backout_requested = false; a_button_pressed = true; OptionsMenu_Twitch_update(); a_button_pressed = false; }
	var _off = !global.tw_enabled;
	var _after = tws_fx_reconnect();
	tws_feat("chat commands switched OFF in the menu stay off after a reconnect", _off && !_after, "row gave off=" + string(_off) + ", after connect enabled=" + string(_after) + ", file chat_commands=" + tws_cfg_read("chat_commands"));
	var _vs1 = variable_global_exists("tw_vs_mode") && global.tw_vs_mode;
	global.tw_vs_mode = true;
	var _vsoff = tws_fx_reconnect();
	global.tw_vs_mode = _vs1;
	tws_feat("switched OFF stays off at a reconnect while VS CHAT is on", !_vsoff, "enabled=" + string(_vsoff));
	global.tw_enabled = false;
	with (_om) { menu_state = menu_state_TWITCH; Twitch_cursor = Twitch.REWARDS; timer = 0; timer2 = 0; Backout_requested = false; a_button_pressed = true; OptionsMenu_Twitch_update(); a_button_pressed = false; }
	var _on = tws_fx_reconnect();
	tws_feat("and switched ON again they come on", _on, "enabled=" + string(_on) + ", file chat_commands=" + tws_cfg_read("chat_commands"));
	tws_fx_cfg(_drop, []);
	twitch_irc_load_config();
	global.tw_enabled = true;

	var _hw = global.tw_halloween_force;
	var _vs = variable_global_exists("tw_vs_mode") && global.tw_vs_mode;
	var _ch = variable_global_exists("tw_challenge") && global.tw_challenge;
	global.tw_halloween_force = 1;
	static _names = ["life", "heal", "protect", "prtc", "shield", "jump", "fairy", "fary", "reflect", "rflc", "cucco", "cuco"];
	for (var _mode = 0; _mode < 2; _mode++)
	{
		global.tw_vs_mode = (_mode == 0); global.tw_challenge = (_mode == 1);
		var _label = (_mode == 0) ? "VS CHAT" : "NO MERCY";
		var _healed = 0, _treats = 0;
		for (var _i = 0; _i < 40; _i++)
		{
			f.hp = 40; global.tw_toast = "";
			twitch_apply("trickortreat", "", "tot" + string(_mode) + "_" + string(_i), 0);
			if (f.hp > 40) _healed++;
			if (string_pos("TREAT!", global.tw_toast) > 0) _treats++;
			with (all) { if (variable_instance_exists(id, "tw_spawned") && tw_spawned) instance_destroy(); }
		}
		tws_feat(_label + ": !trickortreat only ever tricks", _healed == 0 && _treats == 0, string(_healed) + " heals and " + string(_treats) + " TREAT lines in 40 knocks");
		var _through = "";
		for (var _n = 0; _n < array_length(_names); _n++)
		{
			static _forms = ["spell", "magic", ""];
			for (var _fm = 0; _fm < 3; _fm++)
			{
				var _verb = (_forms[_fm] == "") ? _names[_n] : _forms[_fm];
				global.tw_toast = ""; g.spells_active = 0;
				twitch_apply(_verb, (_forms[_fm] == "") ? "" : _names[_n], "tstgate", 0);
				if (string_pos("BLOCKED", global.tw_toast) == 0) _through += " [" + _verb + " " + ((_forms[_fm] == "") ? "" : _names[_n]) + "]";
				tw_effects_clear_all(false);
			}
		}
		tws_feat(_label + ": every spelling of a helping spell is blocked", _through == "", (_through == "") ? string(array_length(_names) * 3) + " spellings" : "got through:" + _through);
	}
	global.tw_vs_mode = _vs; global.tw_challenge = _ch; global.tw_halloween_force = _hw;
	tws_fx_clear();
	return true;
}

// ---- 8: the HALLOWEEN row ----------------------------------------------------------------------
/// an existing player's preference file with one more key in it
function tws_fx_pref(_key, _val) {
	var _p = working_directory + UserPrefFileName;
	var _fh = file_text_open_read(_p); var _t = file_text_read_string(_fh); file_text_close(_fh);
	var _dm = json_decode(_t);
	_dm[? _key] = _val;
	var _fw = file_text_open_write(_p); file_text_write_string(_fw, json_encode(_dm)); file_text_close(_fw);
	ds_map_destroy(_dm);
}

function tws_fx_hw_press() {
	with (global.OPTIONS_MENU) { menu_state = menu_state_OTHER; Other_cursor = Other_HALLOWEEN1; timer = 0; timer2 = 0; Backout_requested = false; a_button_pressed = true; OptionsMenu_Other_update(); a_button_pressed = false; }
}

/// mode number of the row: 0 AUTO, 1 ON, 2 OFF (-1 on the old build, which has no modes)
function tws_fx_hw_mode() {
	return variable_global_exists("halloween_mode") ? variable_global_get("halloween_mode") : -1;
}

function tws_fx_halloween(_s) {
	if (_s.step < 2)
	{
		if (!tws_fx_room(_s, "_TownA_6A")) return false;
		tws_log("---- fix 8: Halloween  (today " + string(current_month) + "/" + string(current_day) + ")");
		_s.hw = global.tw_halloween_force;
		global.tw_halloween_force = -1;
		var _today_big = (current_month == 10 && current_day == 31);
		tws_fx_pref(STR_Halloween + "01", 1); // what a player who first started on Oct 31 has on disk
		load_game_pref();
		tws_feat("a stored Halloween=YES from an old version does not hold all year", global.Halloween1_enabled == _today_big, "big event on = " + string(global.Halloween1_enabled));
		// row OFF: nothing of either, also with halloween=1 in the chat settings file
		global.tw_halloween_force = 1;
		var _p = 0;
		while (_p < 4 && !((tws_fx_hw_mode() == 2) || (tws_fx_hw_mode() < 0 && !global.Halloween1_enabled && _p > 0))) { tws_fx_hw_press(); _p++; }
		tws_feat("HALLOWEEN row OFF: neither the big event nor the small things", !global.Halloween1_enabled && !tw_halloween(),
		         "big " + string(global.Halloween1_enabled) + ", small " + string(tw_halloween()));
		if (variable_global_exists("halloween_mode")) variable_global_set("halloween_mode", 0);
		load_game_pref();
		tws_feat("OFF is still OFF after a restart", tws_fx_hw_mode() == 2 && !global.Halloween1_enabled, "mode " + string(tws_fx_hw_mode()));
		global.tw_halloween_force = -1;
		tws_fx_hw_press(); // OFF -> AUTO
		// AUTO by date
		static _dates = [[10, 23, false, false], [10, 24, true, false], [10, 31, true, true], [11, 1, true, false], [11, 2, false, false]];
		var _bad = "";
		for (var _i = 0; _i < array_length(_dates); _i++)
		{
			global.tws_date = [_dates[_i][0], _dates[_i][1]];
			load_game_pref();
			if (tw_halloween() != _dates[_i][2] || global.Halloween1_enabled != _dates[_i][3])
				_bad += " " + string(_dates[_i][0]) + "/" + string(_dates[_i][1]) + " small " + string(tw_halloween()) + " big " + string(global.Halloween1_enabled) + ";";
		}
		tws_feat("AUTO follows the date: small things Oct 24 to Nov 1, big event Oct 31", _bad == "", (_bad == "") ? "5 dates right" : _bad);
		// ON always
		global.tws_date = [6, 1];
		tws_fx_hw_press(); // AUTO -> ON
		global.tw_halloween_force = 0;
		tws_feat("HALLOWEEN row ON: both, on any day", tws_fx_hw_mode() == 1 && global.Halloween1_enabled && tw_halloween(), "mode " + string(tws_fx_hw_mode()) + " big " + string(global.Halloween1_enabled) + " small " + string(tw_halloween()));
		tws_fx_hw_press(); tws_fx_hw_press(); // ON -> OFF -> AUTO
		global.tw_halloween_force = -1;
		// a game running over midnight follows at the next room
		global.tws_date = [10, 30]; load_game_pref();
		_s.b0 = global.Halloween1_enabled;
		global.tws_date = [10, 31];
		tws_warp("_TownA_01");
		tws_fx_step(_s, 3);
		return false;
	}
	if (_s.t < 60 || !tws_live()) return false;
	tws_feat("the date turns while the game runs: the next room follows", !_s.b0 && global.Halloween1_enabled, "Oct 30 " + string(_s.b0) + " -> room on Oct 31 " + string(global.Halloween1_enabled));
	global.tws_date = undefined;
	load_game_pref();
	global.tw_halloween_force = _s.hw;
	return true;
}

// ---- 9: controller loss and a second controller -------------------------------------------------
function tws_fx_pad_event(_type, _slot) {
	var _map = ds_map_create();
	_map[? "event_type"] = _type; _map[? "pad_index"] = _slot;
	with (Input) Input_System(_map);
	ds_map_destroy(_map);
}

function tws_fx_pad(_s) {
	if (!tws_fx_room(_s, "_TownA_6A")) return false;
	tws_log("---- fix 9: controllers (made-up pad slots, no hardware)");
	var _keep = { slot: Input.gamepad_slot, p2: Input.gamepad_slot_p2, jump: Input.GP_jump };
	static _held = ["GP_Right_held", "GP_Left_held", "GP_Down_held", "GP_Up_held", "GP_Magic_held", "GP_Pause_held", "GP_Attack_held", "GP_Jump_held",
		"GP_Spell_Next_held", "GP_Spell_Prev_held", "GP_Jukebox_Next_held", "GP_Jukebox_Prev_held",
		"GP_Other1_held", "GP_Other2_held", "GP_Other3_held", "GP_Other4_held", "GP_Other5_held", "GP_Other6_held"];
	global.tws_pads = [];
	tws_fx_home(-1);
	Input.gamepad_slot = 6;
	for (var _i = 0; _i < array_length(_held); _i++) variable_instance_set(Input.id, _held[_i], true);
	tws_fx_pad_event("gamepad lost", 6);
	with (Input) Input_update1();
	var _stuck = "";
	for (var _j = 0; _j < array_length(_held); _j++) if (variable_instance_get(Input.id, _held[_j])) _stuck += " " + _held[_j];
	tws_feat("a controller lost with buttons held: nothing stays held", Input.gamepad_slot == -1 && _stuck == "", "slot " + string(Input.gamepad_slot) + ((_stuck == "") ? ", all released" : ", still held:" + _stuck));
	global.tws_pads = [6, 7];
	Input.gamepad_slot = 6; Input.GP_jump = gp_face4; // player 1's own layout
	tws_fx_pad_event("gamepad discovered", 7);
	tws_feat("a second controller leaves player 1 and his layout alone", Input.gamepad_slot == 6 && Input.GP_jump == gp_face4, "slot " + string(Input.gamepad_slot) + ", jump button " + string(Input.GP_jump) + " wanted " + string(gp_face4));
	global.tws_pads = [7];
	tws_fx_pad_event("gamepad lost", 6);
	tws_feat("first one lost, another connected: it takes over with its own layout", Input.gamepad_slot == 7 && Input.GP_jump == Input.GP_jump_DEFAULT, "slot " + string(Input.gamepad_slot) + ", jump button " + string(Input.GP_jump));
	tws_fx_dropout("", -1);
	tws_fx_dropout(", co-op with player 2 on another pad", 8);
	// two pads of one model: the old slot number wins
	tws_fx_home(-1);
	global.tws_guids = {}; global.tws_guids[$ "6"] = "A"; global.tws_guids[$ "9"] = "A";
	global.tws_pads = []; tws_fx_pad_event("gamepad discovered", 6); tws_fx_pad_event("gamepad lost", 6);
	tws_fx_pad_event("gamepad discovered", 9); var _first = Input.gamepad_slot;
	tws_fx_pad_event("gamepad discovered", 6);
	tws_feat("two pads of one model: the one in the old slot gets control back", _first == 9 && Input.gamepad_slot == 6, "first " + string(_first) + ", then " + string(Input.gamepad_slot));
	// calibration halfway, pad drops and another takes over: it must stop
	tws_fx_home(-1);
	global.tws_guids = {}; global.tws_guids[$ "6"] = "A"; global.tws_guids[$ "7"] = "B";
	global.tws_pads = [7]; tws_fx_pad_event("gamepad discovered", 6);
	var _st = "";
	with (global.OPTIONS_MENU)
	{
		var _was = InputConfigState;
		InputConfigState = InputConfigState_CALIBRATE; Calib_active = true; Calib_slot = 6; Calib_step = 3; Calib_bindings = "a:b0,"; Calib_input_clear = false; Calib_msg = ""; timer = 0;
		tws_fx_pad_event("gamepad lost", 6);
		OptionsMenu_InputConfig_update();
		_st = string(Input.gamepad_slot) + ", running " + string(Calib_active) + ", " + Calib_msg;
		tws_feat("calibration stops when another pad takes over", Input.gamepad_slot == 7 && !Calib_active && Calib_msg == "CONTROLLER LOST", "slot " + _st);
		InputConfigState = _was; Calib_active = false; Calib_msg = ""; timer = 0;
	}
	tws_fx_home(-1);
	global.tws_pads = undefined; global.tws_guids = undefined;
	Input.gamepad_slot = _keep.slot; Input.gamepad_slot_p2 = _keep.p2; Input.GP_jump = _keep.jump;
	return true;
}

/// forget every earlier loss, no pad in use, player 2 on _p2
function tws_fx_home(_p2) {
	Input.gamepad_slot = -1; Input.gamepad_slot_p2 = _p2; Input.pad_away = false; Input.pad_home_slot = -1; Input.pad_home_guid = "";
}

/// A in use, drops out, B stands in and is used, A comes back
function tws_fx_dropout(_label, _p2) {
	tws_fx_home(_p2);
	global.tws_guids = {}; global.tws_guids[$ "6"] = "A"; global.tws_guids[$ "7"] = "B"; global.tws_guids[$ "8"] = "A"; global.tws_guids[$ "11"] = "A";
	global.tws_pads = (_p2 < 0) ? [7] : [_p2, 7];
	tws_fx_pad_event("gamepad discovered", 6);
	tws_fx_pad_event("gamepad lost", 6);
	var _stand = Input.gamepad_slot;
	Input.GP_jump = gp_face4; Input.GP_Jump_held = true; Input.GP_Right_held = true; // the second pad is really used
	if (_p2 >= 0) tws_fx_pad_event("gamepad discovered", _p2); // player 2's pad, same model as A: never taken
	var _mid = Input.gamepad_slot;
	tws_fx_pad_event("gamepad discovered", 6);
	tws_feat("dropped pad comes back and gets player 1 again, own layout, nothing held" + _label,
	         _stand == 7 && _mid == 7 && Input.gamepad_slot == 6 && Input.GP_jump == Input.GP_jump_DEFAULT && !Input.GP_Jump_held && !Input.GP_Right_held && Input.gamepad_slot_p2 == _p2,
	         "stand-in " + string(_stand) + "/" + string(_mid) + ", now " + string(Input.gamepad_slot) + ", jump " + string(Input.GP_jump) + ", held " + string(Input.GP_Jump_held) + ", p2 " + string(Input.gamepad_slot_p2));
	// and on another slot number
	tws_fx_pad_event("gamepad lost", 6);
	tws_fx_pad_event("gamepad discovered", 11);
	tws_feat("the same pad back on another slot number gets control too" + _label, Input.gamepad_slot == 11, "slot " + string(Input.gamepad_slot));
}

// ---- the N and M keys ---------------------------------------------------------------------------
function tws_fx_nm(_s) {
	tws_log("---- N / M keys: off and on again");
	var _mv = Audio.mus_vol, _sv = Audio.snd_vol;
	var _g0 = [audio_group_get_gain(audiogroup_mus), audio_group_get_gain(audiogroup_snd)];
	Audio.mus_vol = 7; Audio.snd_vol = 6;
	audio_group_set_gain(audiogroup_mus, 0.7, 0); audio_group_set_gain(audiogroup_snd, 0.6, 0);
	aud_toggle_mus(); var _a = audio_group_get_gain(audiogroup_mus);
	aud_toggle_mus(); var _b = audio_group_get_gain(audiogroup_mus);
	tws_feat("music key: first press mutes, second brings back the old volume", _a == 0 && abs(_b - 0.7) < 0.001, "0.7 -> " + string(_a) + " -> " + string(_b));
	aud_toggle_snd(); _a = audio_group_get_gain(audiogroup_snd);
	aud_toggle_snd(); _b = audio_group_get_gain(audiogroup_snd);
	tws_feat("sound key: first press mutes, second brings back the old volume", _a == 0 && abs(_b - 0.6) < 0.001, "0.6 -> " + string(_a) + " -> " + string(_b));
	Audio.mus_vol = _mv; Audio.snd_vol = _sv;
	audio_group_set_gain(audiogroup_mus, _g0[0], 0); audio_group_set_gain(audiogroup_snd, _g0[1], 0);
	return true;
}

// ---- 10 and "YES unchanged": runs alone, it ends the game --------------------------------------
function tws_fx_combo(_held) {
	global.tws_combo = _held;
}

function tws_fx_quit(_s) {
	if (_s.step < 2)
	{
		if (!tws_fx_room(_s, "_TownA_6A")) return false;
		tws_log("---- quit: YES as before, then Esc on the title screen");
		tws_fx_step(_s, 3);
		return false;
	}
	if (_s.step == 3) // quit menu in play, choose YES -> continue/save screen
	{
		if (_s.t == 1) global.tws_esc = true;
		if (_s.t == 45) global.tws_magic = true; // cursor NO -> YES
		if (_s.t == 60) global.dev_inject_pause = true;
		if (_s.t == 200)
		{
			tws_feat("quit menu YES still goes to the continue / save screen", room == rmB_ContinueSave && g.gui_state == g.gui_state_NONE, "room " + room_get_name(room) + ", gui " + string(g.gui_state));
			room_goto(rmB_Title);
			tws_fx_step(_s, 4);
		}
		return false;
	}
	if (_s.step == 4)
	{
		if (_s.t < 120) return false;
		tws_log("   on " + room_get_name(room) + ", first Esc (the old build closes here)");
		tws_fx_step(_s, 5);
		return false;
	}
	if (_s.step == 5)
	{
		if (_s.t == 1) global.tws_esc = true;
		if (_s.t == 30) { tws_shot("title_press_again"); tws_feat("first Esc on the title screen does not quit", true, "still running, " + room_get_name(room)); }
		if (_s.t == 260) tws_shot("title_after_3s");
		if (_s.t == 270) global.tws_esc = true; // more than 3 s later: counts as a first press again
		if (_s.t == 300) { tws_feat("after about 3 s the next Esc is a first press again", true, "still running"); }
		if (_s.t == 520) { tws_log("   title room_type " + g.room_type); room_goto(rmB_FileSelect); }
		if (_s.t == 640) global.tws_esc = true;
		if (_s.t == 670) { tws_shot("fileselect_press_again"); tws_feat("first Esc on file select does not quit", room == rmB_FileSelect, room_get_name(room) + ", room_type " + g.room_type); }
		if (_s.t == 900) { tws_fx_step(_s, 6); }
		return false;
	}
	if (_s.step == 6) // the controller combination: held stays armed, released + pressed quits
	{
		if (_s.t == 1) { tws_fx_combo(true); }
		else if (_s.t <= 20) { tws_fx_combo(true); }
		else if (_s.t == 21)
		{
			tws_feat("controller combination held does not quit (first press only)", true, "still running after 20 frames held");
			tws_fx_combo(false);
		}
		else if (_s.t == 25)
		{
			tws_log("DONE (quit): " + string(string_count("FAIL", global.tw_selftest_log)) + " FAIL(s) so far; the combination again must close the game now");
			tws_fx_combo(true);
		}
		else if (_s.t > 90) { tws_log("FAIL  [fix]  the second press did not quit"); return true; }
		return false;
	}
	return false;
}
