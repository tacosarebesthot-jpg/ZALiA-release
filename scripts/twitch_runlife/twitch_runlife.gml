// ============================================================================
// 12-25: things the game remembers about THIS playthrough, and how chat feels.
//   ROOM GRAVES  a cross where Link died, one a room, with the number of deaths there
//   NEMESIS      the enemy type that keeps killing him gets a name, more health and harder hits
//   RUN CARD     after the ending: the numbers of the run, then a card about the busiest chatters
//   CHAT MOOD    a face that follows how chat behaves; a nice chat drops a gift, a mean one sends a mob
// Everything that has to survive a restart sits in f.dm_quests (saved as JSON with the slot) under "TWR_".
// ============================================================================

#macro TW_NEMESIS_AT 3     // deaths to one enemy type before it is a nemesis
#macro TW_MOOD_ACT   50    // mood (-100..100) from which chat's mood does something
#macro TW_MOOD_SHOW  20    // ... and from which the face is on screen

function tw_run_get(_key, _def = 0) {
	if (!instance_exists(f)) return _def;
	var _v = f.dm_quests[? "TWR_" + _key];
	return is_undefined(_v) ? _def : _v;
}
function tw_run_set(_key, _v) { if (instance_exists(f)) f.dm_quests[? "TWR_" + _key] = _v; }
function tw_run_add(_key, _n = 1) {
	var _v = tw_run_get(_key) + _n;
	tw_run_set(_key, _v);
	return _v;
}

/// @description  tw_run_top(prefix) -- [name, count] of the highest "TWR_<prefix><name>" of this save, ["", 0] if none
function tw_run_top(_prefix) {
	var _best = ["", 0];
	if (!instance_exists(f)) return _best;
	var _p = "TWR_" + _prefix, _l = string_length(_p), _k = ds_map_find_first(f.dm_quests);
	while (!is_undefined(_k))
	{
		if (is_string(_k) && string_copy(_k, 1, _l) == _p)
		{
			var _n = f.dm_quests[? _k];
			if (is_numeric(_n) && _n > _best[1]) _best = [string_delete(_k, 1, _l), _n];
		}
		_k = ds_map_find_next(f.dm_quests, _k);
	}
	return _best;
}

/// @description  tw_run_live() -- Link is up and playable on a side-scroll screen
function tw_run_live() {
	return instance_exists(g) && instance_exists(f) && instance_exists(global.pc) && g.room_type == "A"
	    && g.gui_state == g.gui_state_NONE && !g.cutscene && !g.FallScene_timer && g.ChangeRoom_timer <= 0 && !global.pc.is_dead;
}

/// @description  tw_runlife_tick() -- from twitch_tick, every frame, with or without chat
function tw_runlife_tick() {
	var _live = tw_run_live();
	if (_live) tw_grave_safe();
	tw_grave_tick(_live);
	tw_nemesis_tick(_live);
	tw_mood_tick(_live);
}

/// @description  tw_run_death() -- from PC_update_death, the frame Link's death is final (the room is still there)
function tw_run_death() {
	if (!instance_exists(g) || g.room_type != "A") return;
	tw_grave_add();
	tw_nemesis_death();
}

// ─── ROOM GRAVES ─────────────────────────────────────────────────────────────

/// the y of the first floor under x,y that a cross can stand on, -1 for a pit, water, lava or spikes
function tw_grave_floor(_x, _y) {
	if (_x < 8 || _x > g.rm_w - 8) return -1;
	var _r = max(0, _y >> 3), _up = 0;
	while (_up < 4 && _r > 0 && (collide_solid_type(_x, _r << 3) & $FF) != 0) { _r--; _up++; }
	for (; _r < global.dg_solid_h; _r++)
	{
		var _t = collide_solid_type(_x, _r << 3) & $FF;
		if (_t == 0) continue;
		if (_t == TID_SPIKE1 || _t == TID_SPIKE2 || _t == TID_LQUID1 || _t == TID_LQUID2 || _t == TID_LQUID3) return -1;
		return _r << 3;
	}
	return -1;
}

/// the last place he stood, for a death in a pit
function tw_grave_safe() {
	var _pc = global.pc;
	if (_pc.vspd != 0) return;
	var _fy = tw_grave_floor(_pc.x, _pc.yb - 4);
	if (_fy < 0 || abs(_fy - _pc.yb) > 8) return;
	global.tw_grave_stand = { rm : g.rm_name, x : _pc.x, y : _fy };
}

function tw_grave_add() {
	var _x = clamp(global.pc.x, 12, max(12, g.rm_w - 12)), _y = tw_grave_floor(_x, global.pc.yb - 4);
	if (_y < 0)
	{
		var _s = global.tw_grave_stand;
		if (!is_struct(_s) || _s.rm != g.rm_name) return;
		_x = _s.x; _y = _s.y;
	}
	var _old = tw_grave_get(g.rm_name), _n = is_array(_old) ? _old[2] + 1 : 1;
	tw_run_set("GRAVE_" + g.rm_name, string(round(_x)) + "," + string(round(_y)) + "," + string(_n));
	if (_n > tw_run_get("ROOMMAX")) tw_run_set("ROOMMAX", _n);
}

/// [x, y, deaths] of the grave in a room, undefined without one
function tw_grave_get(_rm) {
	var _p = string_split(string(tw_run_get("GRAVE_" + _rm, "")), ",");
	return (array_length(_p) == 3) ? [tw_num(_p[0], 0), tw_num(_p[1], 0), tw_num(_p[2], 1)] : undefined;
}

function tw_grave_tick(_live) {
	if (!instance_exists(g)) return;
	var _on = global.tw_graves && g.room_type == "A";
	if (instance_exists(obj_tw_grave))
	{
		if (!_on || obj_tw_grave.rm != g.rm_name) instance_destroy(obj_tw_grave);
		return;
	}
	if (!_on || !_live) return;
	var _g = tw_grave_get(g.rm_name);
	if (is_undefined(_g)) return;
	var _i = instance_create(_g[0], _g[1], obj_tw_grave);
	_i.rm = g.rm_name; _i.deaths = _g[2]; _i.depth = DEPTH_BG1 - 1;   // over the scenery, behind every living thing
}

/// Draw event of obj_tw_grave: x,y = the ground under the middle of the cross. A light stone cross, no outline and no box
/// behind the number (owner 12-25: "the black part needs to go"; K in the drawing is skipped); [x, y, width, colour 0-3] runs.
function tw_grave_draw() {
	static _runs = undefined;
	if (is_undefined(_runs))
	{
		var _art = ["....KKKK....", "....KLGK....", "....KLGK....", ".KKKKLGKKKK.", ".KLLLLGGGDK.", ".KLGGGGGDDK.", ".KKKKLGKKKK.", "....KLGK....",
		            "....KLGK....", "....KLGK....", "....KLGK....", "....KLGK....", "..KKKLGDKK..", ".KLLLGGGDDK.", "KLGGGGGGGDDK", "KKKKKKKKKKKK"];
		_runs = [];
		for (var _r = 0; _r < 16; _r++)
		{
			var _c = 1;
			while (_c <= 12)
			{
				var _ch = string_char_at(_art[_r], _c), _w = 1;
				while (_c + _w <= 12 && string_char_at(_art[_r], _c + _w) == _ch) _w++;
				if (_ch != "." && _ch != "K") array_push(_runs, [_c - 7, _r - 16, _w, string_pos(_ch, "KLGD") - 1]);
				_c += _w;
			}
		}
	}
	var _dim = tw_xmas_dim(), _x = round(x), _y = round(y);
	var _cols = [c_black, merge_colour(c_black, c_white, 0.92), merge_colour(c_black, c_white, 0.68), merge_colour(c_black, c_white, 0.42)];
	if (_dim != c_white) for (var _k = 1; _k < 4; _k++) _cols[_k] = merge_colour(_cols[_k], _dim, 0.6);
	for (var _i = 0; _i < array_length(_runs); _i++)
	{
		var _q = _runs[_i];
		draw_sprite_ext(spr_1x1_WHT, 0, _x + _q[0], _y + _q[1], _q[2], 1, 0, _cols[_q[3]], 1);
	}
	if (deaths < 2) exit;
	var _s = string(min(deaths, 999)), _w2 = string_length(_s) * 8, _nx = _x - (_w2 >> 1), _ny = _y - 25;
	for (var _d = 1; _d <= string_length(_s); _d++)
		draw_sprite_part_ext(spr_Yard_digits, 0, real(string_char_at(_s, _d)) * 8, 0, 8, 8, _nx + (_d - 1) * 8, _ny, 1, 1, _dim, 1);
}

// ─── NEMESIS ─────────────────────────────────────────────────────────────────

/// "moblin" for an enemy that can be a nemesis (the !spawn list without the ones a sword does not kill), "" for the rest
function tw_nemesis_type(_obj) {
	if (_obj == BubbA || _obj == MobyA || _obj == Ra__A) return "";
	var _t = tw_spawn_table();
	for (var _i = 0; _i < array_length(_t); _i++) if (_t[_i][0] == _obj) return _t[_i][2];
	return "";
}

/// @description  tw_hit_note(inst) -- from PC_take_damage: what hit Link last. A shot counts for whoever fired it.
function tw_hit_note(_inst) {
	global.tw_hit_by = ""; global.tw_hit_t = current_time;
	if (!_inst || !instance_exists(_inst)) return;
	var _obj = _inst.object_index;
	if (is_ancestor(_obj, Boss)) { global.tw_hit_by = string_lower(tw_boss_pretty(object_get_name(_obj))); return; }
	if (!is_ancestor(_obj, Enemy))
	{
		var _src = variable_instance_exists(_inst, "source_object") ? _inst.source_object : 0;
		if (_src) _obj = _src;
		else
		{   // most enemies do not sign their shots: the nearest one that throws this kind
			var _best = 1000000, _bx = _inst.x, _shot = _obj;
			with (Enemy) if (variable_instance_exists(id, "projectile") && projectile == _shot && abs(x - _bx) < _best) { _best = abs(x - _bx); _obj = object_index; }
		}
		if (object_exists(_obj) && is_ancestor(_obj, Boss)) { global.tw_hit_by = string_lower(tw_boss_pretty(object_get_name(_obj))); return; }
	}
	global.tw_hit_by = tw_nemesis_type(_obj);
}

function tw_nemesis_is(_inst) {
	return _inst && instance_exists(_inst) && variable_instance_exists(_inst, "tw_nemesis") && _inst.tw_nemesis;
}

/// a death: count it for the enemy that did it; the third one makes it the nemesis
function tw_nemesis_death() {
	var _who = global.tw_hit_by; global.tw_hit_by = "";
	if (_who == "" || current_time - global.tw_hit_t > 3000) return;
	tw_run_add("BY_" + _who);
	if (is_undefined(tw_spawn_row(_who))) return;                 // a boss: counted, never a nemesis
	var _n = tw_run_add("NEM_" + _who), _cur = tw_run_get("NEMESIS", "");
	if (!global.tw_nemesis_on || _n < TW_NEMESIS_AT) return;
	if (_cur == _who) return;
	if (_cur != "" && _n <= tw_run_get("NEM_" + _cur)) return;    // one at a time: the worst one
	tw_run_set("NEMESIS", _who);
	tw_run_set("NEMNAME", choose("STEVE", "GARY", "KEVIN", "BRENDA", "DOUG", "CARL", "LINDA", "KYLE", "GREG", "BARB", "TODD", "DEBRA"));
	tw_toast_push("NEMESIS: " + tw_run_get("NEMNAME") + " THE " + _who, string(_n) + " KILLS. NOW WITH A NAME.", "warn", "egg");
}

function tw_nemesis_tick(_live) {
	var _id = global.tw_nem_id;
	if (_id != noone && !instance_exists(_id)) { _id = noone; global.tw_nem_id = noone; }
	if (_id != noone && _id.state == _id.state_EXPLODE) { tw_nemesis_beaten(); return; }
	if (_id != noone && !_id.state) { _id.tw_nemesis = false; global.tw_nem_id = noone; return; } // left the screen unbeaten (switched off, not destroyed)
	if (_id != noone && !global.tw_nemesis_on) { tw_nemesis_untag(_id); return; }
	if (_id != noone || !_live || !global.tw_nemesis_on) return;
	var _who = tw_run_get("NEMESIS", "");
	if (_who == "") return;
	var _row = tw_spawn_row(_who);
	if (is_undefined(_row)) return;
	var _vl = viewXL(), _vr = viewXR();
	with (Enemy)
	{
		if (object_index != _row[0] || state != state_NORMAL || hp <= 0 || x < _vl || x > _vr) continue;
		if (variable_instance_exists(id, "tw_cameo") || (variable_instance_exists(id, "tw_present") && tw_present > 0)) continue;
		tw_nemesis = true; tw_nem_add = ceil(hp * 0.5); hp += tw_nem_add;
		global.tw_nem_id = id;
		break;
	}
	if (global.tw_nem_id == noone || global.tw_nem_rm == g.rm_name) return;
	global.tw_nem_rm = g.rm_name;
	tw_toast_push(tw_run_get("NEMNAME") + tw_pick([" IS HERE", " REMEMBERS YOU", " IS BACK"]), string(tw_run_get("NEM_" + _who)) + " KILLS. TOUGHER. WORTH XP.", "warn", "egg");
}

/// NEMESIS switched off while he is on screen: an ordinary enemy again
function tw_nemesis_untag(_id) {
	with (_id) { tw_nemesis = false; if (hp > 0) hp = max(1, hp - tw_nem_add); }
	global.tw_nem_id = noone;
}

function tw_nemesis_beaten() {
	var _who = tw_run_get("NEMESIS", ""), _xp = min(500, 50 * tw_run_get("NEM_" + _who));
	global.tw_nem_id = noone; global.tw_nem_rm = "";
	f.xpPending += _xp;
	tw_toast_push(tw_run_get("NEMNAME") + tw_pick([" IS DOWN", " HAS LEFT THE CHAT", " WILL BE MISSED"]), "NEMESIS BEATEN. " + string(_xp) + " XP", "win", "egg");
	tw_run_set("NEM_" + _who, 0); tw_run_set("NEMESIS", "");
	tw_run_add("NEMDOWN");
}

/// @description  tw_nemesis_tag_draw() -- Surface_Draw_End, room space: his name on red over his head
function tw_nemesis_tag_draw() {
	var _id = global.tw_nem_id;
	if (_id == noone || !instance_exists(_id) || _id.state != _id.state_NORMAL) return;
	var _t = string(tw_run_get("NEMNAME", "")), _w = string_length(_t) * 8;
	if (_w == 0) return;
	var _x = clamp(round(_id.xc) - (_w >> 1), viewXL() + 2, viewXR() - _w - 2), _y = max(viewYT() + 26, round(_id.yt) - 12); // 26: under the top bar
	draw_sprite_(spr_1x1_WHT, 0, _x - 2, _y - 2, -1, _w + 4, 12, make_colour_rgb(248, 184, 0));
	draw_sprite_(spr_1x1_WHT, 0, _x - 1, _y - 1, -1, _w + 2, 10, make_colour_rgb(168, 0, 16));
	draw_text_(_x, _y, _t);
}

// ─── RUN CARDS ───────────────────────────────────────────────────────────────
// After the ending: first the player's numbers, then chat's. tw_run_card_build() works both out once (it walks the whole
// save map and picks the jokes); the two draw functions only draw.

#macro TW_CARD_W 33 // letters in a row of a card

function tw_run_card_build() {
	global.tw_card = { rows : tw_run_card_rows(), foot : tw_run_card_foot(), chat : tw_chat_card_rows() };
}

/// @description  tw_run_card_rows() -- [label, value] rows of the player's card; a row with nothing to say is left out
function tw_run_card_rows() {
	var _sec = global.QuestTimer_time div 1000000, _two = function(_v) { return (_v < 10 ? "0" : "") + string(_v); };
	var _r = [["TIME", string(_sec div 3600) + ":" + _two((_sec div 60) mod 60) + ":" + _two(_sec mod 60)], ["DEATHS", string(f.death_count)]];
	var _n = tw_run_get("MOBS");      if (_n > 0)    array_push(_r, ["ENEMIES BEATEN", string(_n)]);
	var _t = tw_run_top("BY_");       if (_t[1] > 0) array_push(_r, ["KILLED MOST BY", tw_card_name(_t[0]) + " " + string(_t[1])]);
	_n = tw_run_get("ROOMMAX");       if (_n > 1)    array_push(_r, ["MOST IN ONE ROOM", string(_n)]);
	_n = tw_run_get("NEMDOWN");       if (_n > 0)    array_push(_r, ["NEMESES BEATEN", string(_n)]);
	return _r;
}

function tw_card_name(_s) { return string_copy(tw_toast_clean(_s), 1, 12); }

/// the line under the player's numbers
function tw_run_card_foot() {
	var _d = f.death_count, _by = tw_run_top("BY_"), _p = [];
	if (_d == 0)       _p = ["ZERO DEATHS. NOBODY BELIEVES YOU."];
	else if (_d < 20)  _p = ["TOO GOOD. CHECK THE PAD.", "CHAT WANTS A RECOUNT."];
	else if (_d < 100) _p = ["ZELDA SLEPT THROUGH ALL OF IT.", "A HERO. EVENTUALLY.", "THE CROSSES WERE NOT CHEAP."];
	else               _p = ["THE GRAVEDIGGER BOUGHT A BOAT.", "THE GAME WON. YOU JUST FINISHED.", "TRIPLE DIGITS. FRAME THIS."];
	if (_by[1] >= 10) array_push(_p, tw_card_name(_by[0]) + " SAYS THANKS.");
	return tw_pick(_p);
}

/// @description  tw_chat_count(who, verb) -- from twitch_apply: one command of one chatter that really landed
function tw_chat_count(_who, _verb) {
	var _w = string_lower(string(_who));
	tw_run_add("CMDS");
	tw_run_add("C_" + _w);
	tw_run_add("V_" + _w + "|" + _verb);
	tw_run_add("U_" + _verb);
}

/// @description  tw_chat_card_rows() -- { top : [{ who, n, verb, vn, joke }] (the five busiest), all : [[label, value]] }
function tw_chat_card_rows() {
	var _o = { top : [], all : [] }, _who = [], _best = {};
	var _k = ds_map_find_first(f.dm_quests);
	while (!is_undefined(_k))
	{
		if (is_string(_k) && string_copy(_k, 1, 4) == "TWR_")
		{
			var _kind = string_copy(_k, 5, 2), _rest = string_delete(_k, 1, 6), _n = f.dm_quests[? _k];
			if (_kind == "C_" && is_numeric(_n)) array_push(_who, { who : _rest, n : _n });
			else if (_kind == "V_" && is_numeric(_n))
			{
				var _bar = string_pos("|", _rest), _name = string_copy(_rest, 1, _bar - 1), _old = _best[$ _name];
				if (is_undefined(_old) || _n > _old[1]) _best[$ _name] = [string_delete(_rest, 1, _bar), _n];
			}
		}
		_k = ds_map_find_next(f.dm_quests, _k);
	}
	array_sort(_who, function(_a, _b) { return (_b.n != _a.n) ? _b.n - _a.n : ((_a.who < _b.who) ? -1 : 1); });
	var _used = [];
	for (var _i = 0; _i < min(5, array_length(_who)); _i++)
	{
		var _c = _who[_i], _v = _best[$ _c.who]; if (is_undefined(_v)) _v = ["", 0];
		array_push(_o.top, { who : tw_card_name(_c.who), n : _c.n, verb : string_copy(tw_toast_clean(_v[0]), 1, 12), vn : _v[1], joke : tw_smack(_v[0], _v[1], _c.n, _i, _used) });
	}
	var _t = tw_run_top("U_");    if (_t[1] > 0) array_push(_o.all, ["MOST SPAMMED", "!" + tw_card_name(_t[0]) + " X" + string(_t[1])]);
	_t = tw_run_top("KILL_");     if (_t[1] > 0) array_push(_o.all, ["KILLED LINK MOST", tw_card_name(_t[0]) + " " + string(_t[1])]);
	_t = tw_run_top("HELP_");     if (_t[1] > 0) array_push(_o.all, ["NICEST", tw_card_name(_t[0]) + " " + string(_t[1])]);
	return _o;
}

/// @description  tw_smack_pool(verb) -- what to say about somebody who mostly types this. About the command, never the person.
function tw_smack_pool(_verb) {
	switch (_verb)
	{
		case "hurt": case "drain": case "attrition": case "dmgup":
			return ["ONE BUTTON. ZERO MERCY.", "HURT PEOPLE HURT LINK.", "LINK HAS A RESTRAINING ORDER."];
		case "curse": case "poison":
			return ["SLOW AND PETTY.", "WOULD NOT DRINK THEIR COFFEE."];
		case "heal": case "refill": case "mp": case "1up": case "invuln": case "fairy": case "undeny":
			return ["UNPAID NURSE.", "THE ONLY ADULT IN CHAT.", "TOO SOFT FOR THIS CHAT."];
		case "spell":
			return ["WIZARD. SELF TAUGHT. IT SHOWS.", "ENOUGH MANA FOR ALL OF US."];
		case "spawn": case "swarm": case "ambush": case "flame": case "heckler": case "haunt":
			return ["NO FRIENDS. SO THEY SPAWN SOME.", "ALWAYS BRINGS UNINVITED GUESTS.", "RUNS A MONSTER DAYCARE."];
		case "slimed": case "beef": case "boulder": case "crush":
			return ["PART OF THE PROBLEM. ALL OF IT.", "ALL WEIGHT. NO SUBTLETY."];
		case "arise": case "link":
			return ["HAS A POULTRY PROBLEM.", "THE COLONEL WANTS TO HIRE THEM."];
		case "flip": case "confuse": case "disorient": case "quantumentangle": case "adhd":
			return ["THE NECK DOCTOR SENDS THE BILL.", "CANNOT LEAVE ONE CONTROL ALONE."];
		case "dark": case "ghost": case "flashbang":
			return ["SAVES ON THE ELECTRIC BILL.", "SCARED OF SEEING THE GAME."];
		case "freeze": case "stasis": case "root": case "deny": case "prison": case "slow": case "ice": case "challenge":
			return ["HALL MONITOR ENERGY.", "WOULD GIVE A HORSE A TICKET.", "FUN POLICE. BADGE AND ALL."];
		case "shrink": case "grow":
			return ["NEVER HAPPY WITH THE SIZE.", "MEASURES ONCE. RESIZES FOREVER."];
		case "speed": case "meth": case "moon":
			return ["SLEEPS TWO HOURS A WEEK.", "THE LIMIT WAS A SUGGESTION."];
		case "music": case "track": case "np":
			return ["THINKS THIS IS A JUKEBOX.", "CAME FOR THE SOUNDTRACK.", "WORST DJ IN HYRULE."];
		case "party": case "disco": case "shake": case "friendship":
			return ["NOBODY INVITED THE DANCE FLOOR.", "FUN AT PARTIES. ONLY THERE."];
		case "catslap":
			return ["THE CAT DID NOT AGREE TO THIS.", "PAWS WHERE NO PAWS BELONG."];
		case "steal": case "tax": case "rust": case "reshuffle":
			return ["COUNT YOUR ITEMS WHEN THEY LEAVE.", "WORKS FOR THE HYRULE TAX OFFICE."];
		case "smite": case "flute":
			return ["PLAYS GOD ON WEEKDAYS.", "BACKSEAT DRIVER WITH POWERS."];
		case "present": case "sleigh": case "trickortreat":
			return ["NICE LIST. BARELY.", "STILL NO SOCKS."];
		case "taunt": case "fatality": case "flawless": case "babality": case "toasty":
			return ["STILL IN THE ARCADE. IT CLOSED.", "NEEDS A HUG AND A QUARTER."];
		case "heylisten":
			return ["NAVI WANTS HER JOB BACK.", "WE HEARD. WE ALL HEARD."];
		case "help": case "version": case "points": case "kills":
			return ["READ THE MANUAL. A LEGEND.", "MANAGER MATERIAL. SADLY."];
		case "niceshot": case "gg": case "thanks": case "whatasave": case "mybad": case "sorry": case "omg": case "holycow": case "sick":
		case "needboost": case "igotit": case "taketheshot": case "thisisrl": case "wow":
			return ["WRONG GAME. NOBODY SAID A WORD.", "WHERE IS YOUR CAR?"];
	}
	return ["THE COOLDOWN KNOWS THEIR NAME.", "KEYBOARD NEEDS A DAY OFF.", "HAS NOT SEEN GRASS THIS QUEST.", "SOMEBODY CHECK ON THEM.", "TYPES FASTER THAN LANE DODGES.", "THE BOTS ARE WORRIED."];
}

/// one joke for a chatter; `used` keeps the card free of repeats
function tw_smack(_verb, _vn, _n, _place, _used) {
	var _p = [];
	if (_n >= 10 && _vn >= _n * 0.7 && irandom(1) == 0) _p = ["KNOWS ONE COMMAND. THIS ONE.", "ONE TRICK. NO PONY."];
	else if (_place == 0 && _n >= 100 && irandom(1) == 0) _p = ["THIS IS A JOB NOW. NO PAY.", "PUT THEM IN THE CREDITS."];
	else if (_n <= 3)  _p = ["BARELY TRIED. STILL ON THE CARD.", "SHOWED UP. THAT IS ALL."];
	else _p = tw_smack_pool(_verb);
	_p = array_concat(_p, []);
	repeat (2)
	{
		for (var _i = array_length(_p) - 1; _i >= 0; _i--) if (array_contains(_used, _p[_i])) array_delete(_p, _i, 1);
		if (array_length(_p) > 0) break;
		_p = array_concat(tw_smack_pool(_verb), tw_smack_pool(""));
	}
	var _l = (array_length(_p) > 0) ? tw_pick(_p) : "NO COMMENT.";
	array_push(_used, _l);
	return _l;
}

/// the box both cards share; returns [left, top, inner width]
function tw_card_box(_x, _y, _w, _h, _ph, _title, _col) {
	var _font = global.dl_game_font[| global.game_font_idx], _pw = TW_CARD_W * 8 + 24;
	var _l = round(_x + (_w - _pw) / 2), _t = round(_y + (_h - _ph) / 2);
	draw_set_alpha(0.85); draw_set_colour(c_black); draw_rectangle(_x, _y, _x + _w, _y + _h, false);
	draw_set_alpha(1); draw_set_colour(_col);
	draw_rectangle(_l, _t, _l + _pw, _t + _ph, false);
	draw_set_colour(c_black); draw_rectangle(_l + 2, _t + 2, _l + _pw - 2, _t + _ph - 2, false);
	tw_toast_text(_l + (_pw - string_length(_title) * 8) / 2, _t + 10, _title, 1, _font, _col);
	draw_set_colour(_col); draw_rectangle(_l + 12, _t + 24, _l + _pw - 12, _t + 24, false);
	return [_l + 12, _t, _pw - 24];
}
function tw_card_pair(_b, _y, _a, _v, _ca, _cv) {
	var _font = global.dl_game_font[| global.game_font_idx];
	tw_toast_text(_b[0], _y, _a, 1, _font, _ca);
	tw_toast_text(_b[0] + _b[2] - string_length(_v) * 8, _y, _v, 1, _font, _cv);
}

function tw_run_card_draw(_x, _y, _w, _h) {
	var _rows = global.tw_card.rows, _n = array_length(_rows), _gold = make_colour_rgb(248, 184, 0), _foot = global.tw_card.foot;
	var _pa = draw_get_alpha(), _pc = draw_get_colour(), _font = global.dl_game_font[| global.game_font_idx];
	var _b = tw_card_box(_x, _y, _w, _h, 62 + _n * 13, "RUN COMPLETE", _gold);
	for (var _i = 0; _i < _n; _i++) tw_card_pair(_b, _b[1] + 34 + _i * 13, _rows[_i][0], _rows[_i][1], c_white, _gold);
	tw_toast_text(_b[0] + (_b[2] - string_length(_foot) * 8) / 2, _b[1] + 42 + _n * 13, _foot, 1, _font, make_colour_rgb(160, 160, 160));
	draw_set_alpha(_pa); draw_set_colour(_pc);
}

function tw_chat_card_draw(_x, _y, _w, _h) {
	var _c = global.tw_card.chat, _n = array_length(_c.top), _m = array_length(_c.all);
	var _green = make_colour_rgb(88, 216, 84), _grey = make_colour_rgb(160, 160, 160), _gold = make_colour_rgb(248, 184, 0);
	var _pa = draw_get_alpha(), _pc = draw_get_colour(), _font = global.dl_game_font[| global.game_font_idx];
	var _b = tw_card_box(_x, _y, _w, _h, 44 + _n * 25 + _m * 12, "NOW YOU, CHAT", _green), _yy = _b[1] + 33;
	for (var _i = 0; _i < _n; _i++)
	{
		var _t = _c.top[_i];
		tw_card_pair(_b, _yy, _t.who, "!" + _t.verb + " X" + string(_t.vn), (_i == 0) ? _gold : c_white, _green);
		tw_toast_text(_b[0], _yy + 10, _t.joke, 1, _font, _grey);
		_yy += 25;
	}
	draw_set_colour(_green); draw_rectangle(_b[0], _yy - 2, _b[0] + _b[2], _yy - 2, false);
	for (var _j = 0; _j < _m; _j++) tw_card_pair(_b, _yy + 4 + _j * 12, _c.all[_j][0], _c.all[_j][1], c_white, _gold);
	draw_set_alpha(_pa); draw_set_colour(_pc);
}

// ─── CHAT MOOD ───────────────────────────────────────────────────────────────
// global.tw_mood_mode: 0 off, 1 the face only, 2 the face and small effects.

function tw_mood_add(_n) {
	if (global.tw_mood_mode <= 0) return;
	global.tw_mood = clamp(global.tw_mood + _n, -100, 100);
}

/// @description  tw_mood_verb(verb, who, helps) -- from twitch_apply, for a command that really landed
function tw_mood_verb(_who, _helps) {
	tw_mood_add(_helps ? 14 : -14);
	if (_helps) tw_run_add("HELP_" + string_lower(string(_who)));
}

/// @description  tw_mood_words(sender, message) -- plain chat counts a little; one message per 10 s and chatter
function tw_mood_words(_who, _msg) {
	static _nice = ["gg", "wp", "ggwp", "nice", "love", "thanks", "ty", "glhf", "pog", "poggers", "hype", "clutch", "goat", "<3", "letsgo", "yay", "wow"];
	static _mean = ["die", "boo", "trash", "loser", "noob", "suffer", "doom", "choke", "ez", "washed"];
	if (global.tw_mood_mode <= 0 || string_char_at(_msg, 1) == "!") return;
	var _k = string_lower(_who), _last = global.tw_mood_said[$ _k];
	if (!is_undefined(_last) && current_time - _last < 10000) return;
	var _w = string_split(string_lower(_msg), " ", true), _s = 0;
	for (var _i = 0; _i < min(40, array_length(_w)); _i++)
	{
		var _t = _w[_i];
		while (string_length(_t) > 1 && string_pos(string_char_at(_t, string_length(_t)), "!.,?") > 0) _t = string_copy(_t, 1, string_length(_t) - 1);
		if (array_contains(_nice, _t)) _s++; else if (array_contains(_mean, _t)) _s--;
	}
	if (_s == 0) return;
	if (variable_struct_names_count(global.tw_mood_said) > 300) global.tw_mood_said = {};
	global.tw_mood_said[$ _k] = current_time;
	tw_mood_add(5 * sign(_s));
}

function tw_mood_tick(_live) {
	if (global.tw_mood_mode <= 0) { global.tw_mood = 0; return; }
	if (global.tw_mood == 0) return;
	global.tw_mood -= sign(global.tw_mood) * min(abs(global.tw_mood), 100 / 14400);   // a full mood is forgotten in 4 minutes
	if (abs(global.tw_mood) < TW_MOOD_ACT) { global.tw_mood_wait = 600; return; }
	if (global.tw_mood_mode < 2 || !_live || !global.tw_enabled) return;
	if (variable_global_exists("tw_selftest") && global.tw_selftest && global.tw_selftest_mode != "soak") return;          // the test calls tw_mood_act() itself
	if (global.tw_mood_wait > 0) { global.tw_mood_wait--; return; }
	global.tw_mood_wait = tw_mood_act() ? 2700 : 300;                                 // 45 s between two, 5 s when there was no room
}

/// @description  tw_mood_act() -- the gift or the mob; true when something came. Uses up half of the mood.
function tw_mood_act() {
	var _id = noone;
	if (global.tw_mood > 0)
	{
		if ((variable_global_exists("tw_vs_mode") && global.tw_vs_mode) || (variable_global_exists("tw_challenge") && global.tw_challenge)) return false; // no help there
		var _spot = tw_present_spot();
		if (is_undefined(_spot)) return false;
		var _low = f.hp * 2 < get_stat_max(STR_Heart);
		_id = _low ? GameObject_create(_spot[0], _spot[1], ReFaA, 1) : GameObject_create(_spot[0], _spot[1], ItmE0, 2);
		if (_id == noone || !instance_exists(_id)) return false;
		tw_toast_push(tw_pick(["CHAT IS BEING NICE", "CHAT LIKES YOU TODAY"]), _low ? "HAVE A FAIRY" : "HAVE SOME MAGIC", "chat");
	}
	else
	{
		if (global.tw_help_only || g.town_num > 0 || instance_exists(Boss) || instance_number(Enemy) >= global.tw_swarm_cap) return false;
		var _face = (global.pc.xScale < 0) ? -1 : 1, _off = [96, 80, -96, -80, 64, -64], _obj = choose(MoblA, GoriA, StalA, Bot_A);
		for (var _i = 0; _i < array_length(_off) && _id == noone; _i++)
		{
			var _x = global.pc.xl + _off[_i] * _face, _y = global.pc.yt - 2;
			if (!tw_present_fits(_x, _y)) continue;
			_id = GameObject_create(_x, _y, _obj, 1);
			if (!_id || !instance_exists(_id)) _id = noone;
		}
		if (_id == noone) return false;
		_id.tw_spawned = true;
		tw_toast_push(tw_pick(["CHAT IS IN A MOOD", "CHAT WOKE UP ANGRY"]), "THEY SENT A FRIEND", "warn", "chat");
	}
	global.tw_mood *= 0.5;
	return true;
}

/// @description  tw_mood_draw() -- Draw GUI End: the face, bottom left, only while chat leans one way
function tw_mood_draw() {
	if (global.tw_mood_mode <= 0 || abs(global.tw_mood) < TW_MOOD_SHOW || !global.tw_enabled) return;
	if (!instance_exists(g) || g.room_type == "B" || g.gui_state != g.gui_state_NONE || g.cutscene) return;
	static _head  = ["...#####...", "..#ooooo#..", ".#ooooooo#.", "#ooooooooo#", "#ooooooooo#", "#ooooooooo#", "#ooooooooo#", "#ooooooooo#", ".#ooooooo#.", "..#ooooo#..", "...#####..."];
	static _eyes  = [[3,3],[3,4],[7,3],[7,4]];
	static _glad  = [[2,6],[8,6],[3,7],[7,7],[4,8],[5,8],[6,8],[3,6],[4,6],[5,6],[6,6],[7,6],[4,7],[5,7],[6,7]];
	static _smile = [[2,6],[8,6],[3,7],[7,7],[4,8],[5,8],[6,8]];
	static _frown = [[3,8],[7,8],[4,7],[5,7],[6,7]];
	static _angry = [[3,8],[7,8],[4,7],[5,7],[6,7],[2,2],[3,2],[8,2],[7,2],[4,3],[6,3]];
	var _m = global.tw_mood, _mouth = (_m >= TW_MOOD_ACT) ? _glad : ((_m > 0) ? _smile : ((_m > -TW_MOOD_ACT) ? _frown : _angry));
	var _col = (_m >= TW_MOOD_ACT) ? make_colour_rgb(88, 216, 84) : ((_m > 0) ? make_colour_rgb(248, 216, 72) : ((_m > -TW_MOOD_ACT) ? make_colour_rgb(252, 152, 56) : make_colour_rgb(248, 56, 0)));
	var _gh = display_get_gui_height(); if (_gh <= 0) _gh = 240;
	var _s = 2 * max(1, floor(_gh / 240)), _x = 4 * _s, _y = _gh - 15 * _s;
	if (abs(_m) >= TW_MOOD_ACT) _y -= _s * abs(sin(current_time / 200));       // it hops while it means it
	var _pa = draw_get_alpha(), _pc = draw_get_colour();
	draw_set_alpha(1);
	for (var _r = 0; _r < 11; _r++) for (var _c = 0; _c < 11; _c++)
	{
		var _p = string_char_at(_head[_r], _c + 1);
		if (_p == ".") continue;
		draw_set_colour(_p == "#" ? c_black : _col);
		draw_rectangle(_x + _c * _s, _y + _r * _s, _x + (_c + 1) * _s - 1, _y + (_r + 1) * _s - 1, false);
	}
	draw_set_colour(c_black);
	for (var _k = 0; _k < 4 + array_length(_mouth); _k++)
	{
		var _q = (_k < 4) ? _eyes[_k] : _mouth[_k - 4];
		draw_rectangle(_x + _q[0] * _s, _y + _q[1] * _s, _x + (_q[0] + 1) * _s - 1, _y + (_q[1] + 1) * _s - 1, false);
	}
	draw_set_alpha(_pa); draw_set_colour(_pc);
}
