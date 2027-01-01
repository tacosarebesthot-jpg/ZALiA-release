/// @description  twitch_jokes -- CHAT JOKES (Z3 port, 2026-09-12) + the achievement-plate toast drawer.
//
// CHAT JOKES: dialogue_jokes.txt (shipped as an included file; a copy in
// %LOCALAPPDATA%\ZALiA\ wins) holds alternate lines for town text, keyed on the
// dialogue data key with the underscores dropped ("02_00_" + "A" -> "0200A").
// The same key may repeat: one of its lines is picked at random every time the
// message shows. A key ending in x ("0200Ax:") is a DIRTY line (cursing); a line
// with a curse word counts as dirty without the tag. The TWITCH options page row
// CHAT JOKES picks NORMAL (original text) / CLEAN (no cursing) / DIRTY (all),
// saved as jokes= in twitch_config.txt. Tokens: {name} = the save name,
// {chatter} = someone from chat (live this session, else the pool),
// {boss} = the boss on screen / last fought / of this palace.
// Hint lines are never listed in the file (owner rule 09-12: jokes must not
// touch anything that affects the game); update_Dialogue also skips every
// hint-flagged key at runtime as a belt-and-braces guard.
//
// Text goes through tw_jokes_format(): tokens -> upper case -> font-safe chars
// (the sprite font has  _/\()*+-.,:'%&!?0-9A-Z) -> word wrap at 10 columns ->
// pages of 4 lines. "<" in a line forces a line break, "|" forces a page break;
// update_Dialogue's writer holds ~50 frames on a page break, clears, continues.

#macro TW_JOKES_COLS 10
#macro TW_JOKES_ROWS 4

function tw_jokes_init() {
	global.tw_jokes_mode      = 1;               // 0 NORMAL, 1 CLEAN, 2 DIRTY
	global.tw_jokes_map       = ds_map_create(); // key -> array of { text, dirty }
	global.tw_jokes_count     = 0;               // keys with at least one line
	global.tw_jokes_alts      = 0;               // lines beyond the first per key
	global.tw_jokes_dirty     = 0;
	global.tw_jokes_last_key  = "";
	global.tw_jokes_last_pick = -1;
	global.tw_chatters        = [];              // pool: chatters.txt + the chatters: line
	global.tw_chatters_live   = [];              // seen live this session, oldest first
	global.tw_last_boss       = "";              // object name of the last Boss seen (twitch_tick)

	// jokes= / autosave= from twitch_config.txt. twitch_irc_load_config only runs when the
	// IRC link is used, and both features work without chat, so read them here at boot.
	global.tw_jokes_mode = clamp(tw_num(tw_config_get("jokes", "1"), 1), 0, 2);
	global.tw_autosave   = (tw_num(tw_config_get("autosave", "1"), 1) != 0);
	global.tw_rl         = (tw_num(tw_config_get("rl", "1"), 1) != 0);       // ROCKET LEAGUE quick-chat plates (round 11); most of it fires with no chat at all
	global.tw_loz_jingle = (tw_num(tw_config_get("loz_jingle", "1"), 1) != 0); // loz_jingle=0 keeps the theme's own item fanfare
	// v2.1.4 player options (TWITCH OPTIONS page). Runs after the g_Create defaults, so saved values win.
	global.tw_toast_secs = {
		// owner 09-15: music and game toasts default OFF (players turn them on); chat stays 4 s
		music : clamp(round(tw_num(tw_config_get("toast_music", "0"), 0)), 0, TW_TOAST_SECS_MAX),
		chat  : clamp(round(tw_num(tw_config_get("toast_chat",  "4"), 4)), 0, TW_TOAST_SECS_MAX),
		game  : clamp(round(tw_num(tw_config_get("toast_game",  "0"), 0)), 0, TW_TOAST_SECS_MAX)
	};
	global.tw_splash_enabled = (tw_num(tw_config_get("splash", "1"), 1) != 0);
	global.QuestTimer_scale  = (tw_num(tw_config_get("bigtimer", "1"), 1) != 0) ? 1.25 : 1;

	tw_jokes_load();
	tw_chatters_load();
}

/// @description  tw_config_get(key, default) -- one value out of twitch_config.txt ("key=value" lines,
/// # comments). Boot-time reads for settings that must work before the IRC client ever loads.
function tw_config_get(_key, _default) {
	var _name = "twitch_config.txt";
	if (!file_exists(_name)) return _default;
	var _fh = file_text_open_read(_name);
	if (_fh == -1) return _default;
	var _want = string_lower(string(_key));
	var _out = _default;
	while (!file_text_eof(_fh))
	{
		var _line = tw_trim(file_text_readln(_fh));
		var _eq = string_pos("=", _line);
		if (_eq > 1 && string_char_at(_line, 1) != "#"
		&&  string_lower(tw_trim(string_copy(_line, 1, _eq - 1))) == _want)
		{   _out = tw_trim(string_copy(_line, _eq + 1, string_length(_line) - _eq));  }
	}
	file_text_close(_fh);
	return _out;
}

/// @description  tw_jokes_load() -- (re)read dialogue_jokes.txt into global.tw_jokes_map.
function tw_jokes_load() {
	ds_map_clear(global.tw_jokes_map);
	global.tw_jokes_count = 0; global.tw_jokes_alts = 0; global.tw_jokes_dirty = 0;

	var _name = "dialogue_jokes.txt";
	if (!file_exists(_name)) { if (DEV) show_debug_message("[JOKES] no " + _name); return; }
	var _fh = file_text_open_read(_name);
	if (_fh == -1) return;

	while (!file_text_eof(_fh))
	{
		var _line = file_text_readln(_fh);
		_line = tw_trim(_line);
		if (_line == "") continue;
		if (string_char_at(_line, 1) == "#") continue;
		var _colon = string_pos(":", _line);
		if (_colon <= 1) continue;

		var _key  = string_upper(tw_trim(string_copy(_line, 1, _colon - 1)));
		var _text = tw_trim(string_copy(_line, _colon + 1, string_length(_line) - _colon));

		if (_key == "CHATTERS")
		{
			var _names = string_split(_text, ",", true);
			for (var _i = 0; _i < array_length(_names); _i++) tw_chatter_pool_add(tw_trim(_names[_i]), false);
			continue;
		}

		var _dirty = false;
		if (string_char_at(_key, string_length(_key)) == "X" && string_length(_key) > 1)
		{
			_dirty = true;
			_key = string_copy(_key, 1, string_length(_key) - 1);
		}
		if (_text == "") continue;
		if (!_dirty) _dirty = tw_jokes_is_dirty(_text);

		var _arr = global.tw_jokes_map[? _key];
		if (is_undefined(_arr)) { _arr = []; global.tw_jokes_count++; }
		else global.tw_jokes_alts++;
		array_push(_arr, { text : _text, dirty : _dirty });
		global.tw_jokes_map[? _key] = _arr;
		if (_dirty) global.tw_jokes_dirty++;
	}
	file_text_close(_fh);

	if (DEV) show_debug_message("[JOKES] " + string(global.tw_jokes_count) + " keys, +" + string(global.tw_jokes_alts)
		+ " alternates, " + string(global.tw_jokes_dirty) + " dirty, mode " + tw_jokes_mode_label());
}

function tw_jokes_mode_label() {
	if (!variable_global_exists("tw_jokes_mode")) return "CLEAN";
	return global.tw_jokes_mode == 0 ? "NORMAL" : (global.tw_jokes_mode == 2 ? "DIRTY" : "CLEAN");
}

/// @description  tw_jokes_set_mode(m) -- 0/1/2, persisted to twitch_config.txt.
function tw_jokes_set_mode(_m) {
	global.tw_jokes_mode = clamp(floor(_m), 0, 2);
	twitch_config_save();
}

/// @description  tw_jokes_is_dirty(text) -- whole-word curse check (same list as Z3).
function tw_jokes_is_dirty(_text) {
	static _words = ["fuck", "fucking", "fucked", "fucker", "fuckin", "shit", "shitty", "bullshit", "ass",
		"asses", "badass", "bitch", "bitches", "damn", "dammit", "goddamn", "cunt", "dick",
		"cock", "pussy", "whore", "whores", "tits", "nowyafuckedup", "fucterbud"];
	var _t = string_lower(string(_text)) + " ";
	var _w = "";
	var _n = string_length(_t);
	for (var _i = 1; _i <= _n; _i++)
	{
		var _c = string_char_at(_t, _i);
		if (_c >= "a" && _c <= "z") { _w += _c; continue; }
		if (_w != "")
		{
			for (var _j = 0; _j < array_length(_words); _j++) if (_w == _words[_j]) return true;
			_w = "";
		}
	}
	return false;
}

/// @description  tw_jokes_pick(key, fallback, save_name) -- a formatted joke for this key,
/// or the fallback (the original text) when the mode says no / nothing fits.
function tw_jokes_pick(_key, _fallback, _save_name) {
	if (!variable_global_exists("tw_jokes_map") || global.tw_jokes_mode <= 0) return _fallback;
	var _arr = global.tw_jokes_map[? string_upper(string(_key))];
	if (is_undefined(_arr)) return _fallback;

	var _ok = [];
	for (var _i = 0; _i < array_length(_arr); _i++)
		if (global.tw_jokes_mode == 2 || !_arr[_i].dirty) array_push(_ok, _i);
	if (array_length(_ok) == 0) return _fallback;

	var _pick = _ok[irandom(array_length(_ok) - 1)];
	// not the same alternate twice in a row for the same NPC
	if (array_length(_ok) > 1 && _key == global.tw_jokes_last_key && _pick == global.tw_jokes_last_pick)
		_pick = _ok[irandom(array_length(_ok) - 1)];
	global.tw_jokes_last_key  = _key;
	global.tw_jokes_last_pick = _pick;

	var _out = tw_jokes_format(_arr[_pick].text, _save_name);
	if (_out == "") return _fallback;
	return _out;
}

/// @description  tw_jokes_format(text, save_name) -> "LINE<LINE<LINE<LINE|LINE..." for the dialogue writer.
function tw_jokes_format(_text, _save_name) {
	var _t = string(_text);
	while (string_pos("{chatter}", _t) > 0) _t = string_replace(_t, "{chatter}", tw_chatter_pick());
	if (string_pos("{boss}", _t) > 0) _t = string_replace_all(_t, "{boss}", (tw_boss_name() == "THUNDERBIRD") ? "T-BIRD" : tw_boss_name());
	if (string_pos("{name}", _t) > 0)
	{
		var _nm = string_upper(tw_trim(string(_save_name)));
		if (_nm == "") _nm = "LINK";
		_t = string_replace_all(_t, "{name}", _nm);
	}
	// font-safe characters only, plus the two control characters ("_" would be the writer's CHAR_BLANK)
	var _clean = tw_font_clean(_t, "<|");

	// wrap: pages ("|") of paragraphs ("<") of words
	var _pages_out = [];
	var _pages = string_split(_clean, "|", true);
	for (var _p = 0; _p < array_length(_pages); _p++)
	{
		var _lines = [];
		var _paras = string_split(_pages[_p], "<", true);
		for (var _q = 0; _q < array_length(_paras); _q++)
		{
			var _words = string_split(_paras[_q], " ", true);
			var _cur = "";
			for (var _w = 0; _w < array_length(_words); _w++)
			{
				var _word = _words[_w];
				while (string_length(_word) > TW_JOKES_COLS)   // a word longer than the box: hard split
				{
					if (_cur != "") { array_push(_lines, _cur); _cur = ""; }
					array_push(_lines, string_copy(_word, 1, TW_JOKES_COLS));
					_word = string_delete(_word, 1, TW_JOKES_COLS);
				}
				if (_word == "") continue;
				if (_cur == "") _cur = _word;
				else if (string_length(_cur) + 1 + string_length(_word) <= TW_JOKES_COLS) _cur += " " + _word;
				else { array_push(_lines, _cur); _cur = _word; }
			}
			if (_cur != "") array_push(_lines, _cur);
		}
		// balanced pages: 5 lines -> 3+2, not 4+1 (no one-line orphan page)
		var _nl = array_length(_lines);
		if (_nl == 0) continue;
		var _npg = ceil(_nl / TW_JOKES_ROWS);
		var _per = ceil(_nl / _npg);
		for (var _l = 0; _l < _nl; _l += _per)
		{
			var _page = "";
			for (var _r = _l; _r < min(_l + _per, _nl); _r++)
				_page += (_page == "" ? "" : "<") + _lines[_r];
			if (_page != "") array_push(_pages_out, _page);
		}
	}
	var _out = "";
	for (var _o = 0; _o < array_length(_pages_out); _o++) _out += (_out == "" ? "" : "|") + _pages_out[_o];
	return _out;
}

// ─── chatter pool ──────────────────────────────────────────────────────────────

function tw_chatter_pool_has(_arr, _name) {
	var _l = string_lower(_name);
	for (var _i = 0; _i < array_length(_arr); _i++) if (string_lower(_arr[_i]) == _l) return true;
	return false;
}

function tw_chatter_pool_add(_name, _persist) {
	var _n = tw_trim(string(_name));
	if (_n == "" || string_length(_n) > 25) return false;
	if (string_char_at(_n, 1) == "#") return false;
	if (tw_chatter_pool_has(global.tw_chatters, _n)) return false;
	array_push(global.tw_chatters, _n);
	if (_persist)
	{
		var _f = file_text_open_append("chatters.txt");   // save area, remembered for the next stream
		if (_f != -1) { file_text_write_string(_f, _n); file_text_writeln(_f); file_text_close(_f); }
	}
	return true;
}

function tw_chatters_load() {
	if (!file_exists("chatters.txt")) return;
	var _fh = file_text_open_read("chatters.txt");
	if (_fh == -1) return;
	while (!file_text_eof(_fh)) tw_chatter_pool_add(tw_trim(file_text_readln(_fh)), false);
	file_text_close(_fh);
}

/// @description  tw_chatter_note(name) -- every PRIVMSG sender (twitch_irc_handle_line), commands or not.
function tw_chatter_note(_name) {
	if (!variable_global_exists("tw_chatters")) return;
	var _n = tw_trim(string(_name));
	if (_n == "" || _n == "chat") return;
	static _bots = ["streamelements", "nightbot", "moobot", "fossabot", "wizebot", "sery_bot", "soundalerts", "streamlabs"];
	var _l = string_lower(_n);
	for (var _i = 0; _i < array_length(_bots); _i++) if (_l == _bots[_i]) return;

	if (!tw_chatter_pool_has(global.tw_chatters_live, _n))
	{
		array_push(global.tw_chatters_live, _n);
		while (array_length(global.tw_chatters_live) > 40) array_delete(global.tw_chatters_live, 0, 1);
	}
	// the selftest types as "tstchatter", "tstcd" ...: those must not be remembered for the next
	// stream (six of them were found in the owner's chatters.txt, 2026-10-01)
	tw_chatter_pool_add(_n, !(variable_global_exists("tw_selftest") && global.tw_selftest));
}

/// @description  tw_chatter_pick() -- a font-safe chatter name: 2 in 3 from the last few live
/// chatters when there are any, else the pool, else "CHAT".
function tw_chatter_pick() {
	var _name = "";
	var _live = variable_global_exists("tw_chatters_live") ? global.tw_chatters_live : [];
	var _pool = variable_global_exists("tw_chatters")      ? global.tw_chatters      : [];
	if (array_length(_live) > 0 && (array_length(_pool) == 0 || irandom(2) > 0))
	{
		var _n = array_length(_live);
		var _from = max(0, _n - 8);
		_name = _live[_from + irandom(_n - 1 - _from)];
	}
	else if (array_length(_pool) > 0) _name = _pool[irandom(array_length(_pool) - 1)];
	if (_name == "") _name = "CHAT";
	_name = string_upper(_name);
	_name = string_replace_all(_name, "_", "");
	if (string_length(_name) > TW_JOKES_COLS) _name = string_copy(_name, 1, TW_JOKES_COLS);
	return _name;
}

// ─── boss token ────────────────────────────────────────────────────────────────

function tw_boss_pretty(_obj_name) {
	var _u = string_upper(string(_obj_name));
	if (string_pos("LONK", _u) > 0 || string_pos("SHADOW", _u) > 0) return "DARK LINK";
	if (string_pos("HELMET", _u) > 0)   return "HELMETHEAD";
	if (string_pos("REBONACK", _u) > 0) return "REBONACK";
	if (string_pos("HORSE", _u) > 0)    return "HORSEHEAD";
	if (string_pos("CAROCK", _u) > 0)   return "CAROCK";
	if (string_pos("GOOMA", _u) > 0)    return "GOOMA";
	if (string_pos("BARBA", _u) > 0)    return "BARBA";
	if (string_pos("THUNDER", _u) > 0)  return "THUNDERBIRD";
	var _l = string_letters(_u);
	if (_l == "") return "";
	return string_copy(_l, 1, TW_JOKES_COLS);
}

/// @description  tw_boss_name() -- the Boss on screen, else the last one seen, else this palace's, else Horsehead.
function tw_boss_name() {
	var _n = "";
	if (instance_exists(Boss)) { with (Boss) { _n = object_get_name(object_index); break; } }
	if (_n == "" && variable_global_exists("tw_last_boss")) _n = global.tw_last_boss;
	var _out = tw_boss_pretty(_n);
	if (_out == "")
	{
		var _d = 0;
		try { _d = g.dungeon_num; } catch (_e) { _d = 0; }
		switch (_d)
		{
			case 1: _out = "HORSEHEAD";   break;
			case 2: _out = "HELMETHEAD";  break;
			case 3: _out = "REBONACK";    break;
			case 4: _out = "CAROCK";      break;
			case 5: _out = "GOOMA";       break;
			case 6: _out = "BARBA";       break;
			case 7: _out = "THUNDERBIRD"; break;
			default: _out = "HORSEHEAD";  break;
		}
	}
	return _out;
}

// ─── TOASTS: achievement plate (owner 09-12: "the toast notices we have suck ass") ─
//
// One drawer for everything that used to be green text at the bottom: chat verbs,
// NOW PLAYING, CHAT KILL, level-up, link status, KONAMI. Plates stack bottom-left,
// slide in from the left edge, hold, slide out; a bar under the text drains as the
// plate times out. Sprite-font text, palette white for the title and the darker
// GUI palette for the second line, plate colour by kind:
//   "chat" lime (a viewer did something), "music" aqua, "win" yellow, "warn" red, "info" white.
// The old globals still work: tw_toast_legacy_poll() turns a freshly set
// tw_toast/konami_toast/tw_np_timer into a plate, so no caller had to change.

function tw_toast_clean(_s) {
	return tw_trim(tw_font_clean(_s, ""));
}

/// @description  tw_font_clean(text, extra) -- upper case, sprite-font characters only ("\"" -> "'",
/// ";" -> ",", "_" -> space, anything non-ASCII dropped); extra = control characters to let through.
function tw_font_clean(_s, _extra) {
	var _t = string_upper(string(_s));
	var _ok = FONT_LAYOUT + string(_extra);
	var _out = "";
	var _n = string_length(_t);
	for (var _i = 1; _i <= _n; _i++)
	{
		var _c = string_char_at(_t, _i);
		if (_c == "\"") _c = "'";
		else if (_c == ";") _c = ",";
		else if (_c == "_") _c = " ";
		else if (ord(_c) > 127) continue;
		if (string_pos(_c, _ok) > 0) _out += _c;
	}
	return _out;
}

// ─── TOAST SETTINGS (v2.1.4, owner 09-14: "give the user options") ──────────────
// Three player-facing toast types, each OFF or a hold time in seconds (TWITCH OPTIONS page):
//   "music" = NOW PLAYING, "chat" = anything a viewer did (plate kind "chat"),
//   "game"  = everything else (win/warn/info: killed by, crushed, level up, reflect hint,
//             konami, chat link status, the MK2 fallback line).
// Saved as toast_music= / toast_chat= / toast_game= in twitch_config.txt.
#macro TW_TOAST_SECS_MAX 30

function tw_toast_steps() {
	// OFF, then every whole second up to TW_TOAST_SECS_MAX (owner 09-14: "let them decide times")
	static _steps = undefined;
	if (is_undefined(_steps))
	{
		_steps = array_create(TW_TOAST_SECS_MAX + 1, 0);
		for (var _i = 0; _i <= TW_TOAST_SECS_MAX; _i++) _steps[_i] = _i;
	}
	return _steps;
}

function tw_toast_cat(_kind) {
	if (_kind == "music") return "music";
	if (_kind == "chat")  return "chat";
	return "game";
}

// "egg" = MK2 lines and easter eggs (Konami, dev code). Owner 09-15: those always show, 5 s,
// and no setting gates them. MUSIC and GAME toasts default OFF; players turn them on in TWITCH OPTIONS.
// "system" = notices the player has to see (unreadable save, controller lost, settings reset).
// They were first filed under "game", which is OFF by default, so none of them ever showed.
function tw_toast_secs_get(_cat) {
	if (_cat == "egg" || _cat == "system") return 5;
	if (!variable_global_exists("tw_toast_secs") || !is_struct(global.tw_toast_secs))
		global.tw_toast_secs = { music : 0, chat : 4, game : 0 };
	var _v = variable_struct_get(global.tw_toast_secs, _cat);
	return is_undefined(_v) ? 5 : _v;
}

/// @description  tw_toast_secs_step(cat, dir) -- next/previous hold time for a toast type, wrapping OFF <-> 10S.
function tw_toast_secs_step(_cat, _dir) {
	var _steps = tw_toast_steps();
	var _n   = array_length(_steps);
	var _cur = tw_toast_secs_get(_cat);
	var _idx = 0;
	for (var _i = 0; _i < _n; _i++) { if (_steps[_i] <= _cur) _idx = _i; }
	_idx = (_idx + sign(_dir) + _n) mod _n;
	variable_struct_set(global.tw_toast_secs, _cat, _steps[_idx]);
}

function tw_toast_secs_label(_cat) {
	var _v = tw_toast_secs_get(_cat);
	return (_v <= 0) ? "OFF" : (string(_v) + "S");
}

/// @description  tw_toast_push(title, sub, kind) -- queue one plate. kind: chat/music/win/warn/info.
/// cat (optional) = "music" / "chat" / "game" when the colour kind does not say which setting owns
/// the plate -- e.g. Rocket League game callouts use the lime "chat" colour but are GAME TOASTS.
function tw_toast_push(_title, _sub, _kind, _cat = "") {
	if (!variable_global_exists("tw_toasts")) global.tw_toasts = [];
	var _c    = (string(_cat) != "") ? string(_cat) : tw_toast_cat(string(_kind));
	var _secs = tw_toast_secs_get(_c);
	if (_secs <= 0) return;   // this toast type is OFF on the TWITCH OPTIONS page
	var _t = tw_toast_clean(_title);
	var _s = tw_toast_clean(_sub);
	if (_t == "") return;
	static _MAXT = 26;
	static _MAXS = 30;
	var _t2 = "";
	if (string_length(_t) > _MAXT)
	{	// a long title wraps at a word boundary onto a second title line; nothing is cut
		var _cut = _MAXT;
		while (_cut > 10 && string_char_at(_t, _cut) != " ") _cut--;
		if (_cut <= 10) _cut = _MAXT;
		_t2 = tw_trim(string_delete(_t, 1, _cut));
		_t  = tw_trim(string_copy(_t, 1, _cut));
		if (string_length(_t2) > _MAXT) _t2 = string_copy(_t2, 1, _MAXT - 1) + ".";
	}
	if (_s == "" && _t2 != "") { _s = _t2; _t2 = ""; }   // a one-liner's tail reads fine as the dim sub line
	if (string_length(_s) > _MAXS) _s = string_copy(_s, 1, _MAXS - 1) + ".";

	// the same plate twice within half a second is spam (e.g. !song sets both toast globals);
	// title AND sub, so two chatters doing the same verb both get their plate
	var _n = array_length(global.tw_toasts);
	if (_n > 0)
	{
		var _last = global.tw_toasts[_n - 1];
		if (_last.title == _t && _last.sub == _s && _last.age < 30) return;
	}
	// 12-25: the same plate again while it is still up counts up on it ("!HEAL X3") instead of adding one
	for (var _m = _n - 1; _m >= 0; _m--)
	{
		var _o = global.tw_toasts[_m];
		if (_o.title != _t || _o.title2 != _t2 || _o.kind != string(_kind) || _o.cat != _c || _o.age >= _o.life - 10) continue;
		if (string(_kind) != "music") _o.num++;
		if (string_pos("FROM ", _s) == 1 && string_pos("FROM ", _o.sub) == 1)
		{
			var _name = string_delete(_s, 1, 5);
			if (!array_contains(_o.who, _name)) array_push(_o.who, _name);
			var _all = "FROM " + _o.who[0], _in = 1;
			while (_in < array_length(_o.who) && string_length(_all + ", " + _o.who[_in]) <= _MAXS - 4) { _all += ", " + _o.who[_in]; _in++; }
			if (_in < array_length(_o.who)) _all += " +" + string(array_length(_o.who) - _in);
			_o.sub = _all;
		}
		else _o.sub = _s;
		_o.age = min(_o.age, 12);
		return;
	}
	// hold time = the player's setting for this toast type (TWITCH OPTIONS page), in real seconds
	var _fps  = game_get_speed(gamespeed_fps); if (_fps <= 0) _fps = 60;
	var _life = max(30, round(_secs * _fps));
	array_push(global.tw_toasts, { title : _t, title2 : _t2, sub : _s, kind : string(_kind), cat : _c, age : 0, life : _life,
	                               num : 1, wait : 0, y : -1, who : (string_pos("FROM ", _s) == 1) ? [string_delete(_s, 1, 5)] : [] });
	// the oldest ones are on screen (tw_toast_draw), at most four wait behind them
	while (array_length(global.tw_toasts) > global.tw_toast_max + 4) array_delete(global.tw_toasts, global.tw_toast_max, 1);
}

/// @description  tw_rl_swing(swinging) -- ROCKET LEAGUE (round 11) WHIFF counter. Called once a
/// frame from PC_update_SwordHB_xy with "the PC's sword is out this frame". A swing is the RISING
/// edge; the swing BEFORE it is what gets scored, because a hit can land on any frame of a swing
/// (and one frame later still -- enemies read attack_bits from the previous frame). Five scored
/// swings in a row with nothing hit is a WHIFF. Lives here so the hook stays one line.
function tw_rl_swing(_swinging) {
	if (!variable_global_exists("tw_rl")) return;
	if (global.tw_rl && _swinging && !global.tw_rl_swinging)
	{
		if (global.tw_rl_hit) global.tw_rl_swings = 0;   // the last one landed -- streak broken
		else                  global.tw_rl_swings++;
		global.tw_rl_hit = false;
		if (global.tw_rl_swings >= 5)
		{
			global.tw_rl_swings = 0;
			var _wh = tw_pick_pair([["WHIFF", "5 SWINGS, 0 HITS"], ["TAKE THE SHOT!", "5 SWINGS, 0 HITS"], ["NICE SHOT!", "5 SWINGS, 0 HITS"], ["WHIFF", "5 SWINGS. THE AIR SURVIVED."], ["I GOT IT!", "5 SWINGS. HE DID NOT."]]);
			tw_toast_push(_wh[0], _wh[1], "warn");
		}
	}
	global.tw_rl_swinging = _swinging;
}

/// @description  tw_toast_from_line(text) -- the legacy one-line toast strings become title/sub/kind.
function tw_toast_from_line(_line) {
	var _l = string(_line);
	var _p = string_pos(" -> ", _l);
	if (_p > 0)
	{	// "chatter -> what happened"
		var _who = string_copy(_l, 1, _p - 1);
		var _msg = string_delete(_l, 1, _p + 3);
		tw_toast_push(_msg, "FROM " + _who, "chat");
		return;
	}
	var _u = string_upper(_l);
	if (string_pos("NOW PLAYING: ", _u) == 1) { tw_toast_push(string_delete(_l, 1, 13), "NOW PLAYING", "music"); return; }
	if (string_pos("ZALIA ", _u) == 1) { tw_toast_push(_l, tw_pick(["", "STILL A FAN GAME."]), "info"); return; } // !version
	var _kind = "info";
	if (string_pos("CHAT KILL", _u) > 0 || string_pos("LEVEL UP", _u) > 0 || string_pos("FLAWLESS", _u) > 0
	||  string_pos("FATALITY", _u) > 0  || string_pos("FRIENDSHIP", _u) > 0 || string_pos("KONAMI", _u) > 0
	||  string_pos("UNLOCKED", _u) > 0 || string_pos(", LINK 0", _u) > 0)  _kind = "win";
	else if (string_pos("LOST", _u) > 0 || string_pos("RECONNECT", _u) > 0 || string_pos("FAIL", _u) > 0) _kind = "warn";
	else if (string_pos("CHAT LINK", _u) > 0 || string_pos("TWITCH", _u) > 0 || string_pos("VS CHAT", _u) > 0) _kind = "info";
	// MK2 lines (splash fallback, flawless tracker, mk strings) are easter eggs: always shown (owner 09-15)
	var _cat = "";
	if (string_pos("FLAWLESS", _u) > 0 || string_pos("FATALITY", _u) > 0 || string_pos("FRIENDSHIP", _u) > 0
	||  string_pos("BABALITY", _u) > 0 || string_pos("TOASTY", _u) > 0) _cat = "egg";
	tw_toast_push(_l, "", _kind, _cat);
}

/// @description  tw_toast_legacy_poll() -- adopt the old globals the moment a caller sets them.
function tw_toast_legacy_poll() {
	if (!variable_global_exists("tw_toast_seen")) { global.tw_toast_seen = 0; global.tw_konami_seen = 0; global.tw_np_seen = 0; }
	if (variable_global_exists("tw_np_timer"))
	{
		if (global.tw_np_timer > global.tw_np_seen)
		{
			if (variable_global_exists("tw_np_name") && string(global.tw_np_name) != "")
				tw_toast_push(global.tw_np_name, "NOW PLAYING", "music");
			global.tw_np_timer = 0;
		}
		global.tw_np_seen = global.tw_np_timer;
	}
	if (variable_global_exists("tw_toast_timer"))
	{
		if (global.tw_toast_timer > global.tw_toast_seen)
		{
			if (variable_global_exists("tw_toast")) tw_toast_from_line(global.tw_toast);
			global.tw_toast_timer = 0;
		}
		global.tw_toast_seen = global.tw_toast_timer;
	}
	if (variable_global_exists("konami_toast_timer"))
	{
		if (global.konami_toast_timer > global.tw_konami_seen)
		{
			if (variable_global_exists("konami_toast")) 
			{   tw_toast_push(global.konami_toast, global.konami_toast_sub, "win", "egg"); global.konami_toast_sub = "KONAMI";  } // easter egg: always shown
			global.konami_toast_timer = 0;
		}
		global.tw_konami_seen = global.konami_toast_timer;
	}
}

function tw_toast_kind_colour(_kind) {
	switch (string(_kind))
	{
		case "chat":  return make_colour_rgb(88, 216, 84);    // NES green
		case "music": return make_colour_rgb(60, 188, 252);   // NES light blue
		case "win":   return make_colour_rgb(248, 184, 0);    // NES yellow
		case "warn":  return make_colour_rgb(248, 56, 0);     // NES red
	}
	return make_colour_rgb(252, 252, 252);
}

/// @description  tw_toast_text(x, y, str, scale, font, colour) -- sprite-font text; colour -1 = palette white,
/// -2 = palette dim, else the font blended with that colour (icon glyphs).
function tw_toast_text(_x, _y, _str, _s, _font, _col) {
	var _cw = sprite_get_width(_font);
	var _n = string_length(_str);
	if (_col == -1) pal_swap_set(global.palette_image, global.PI_GUI1);
	else if (_col == -2) pal_swap_set(global.palette_image, global.PI_GUI3);
	for (var _i = 1; _i <= _n; _i++)
	{
		var _c = string_char_at(_str, _i);
		if (_c == " ") continue;
		var _idx = string_pos(_c, FONT_LAYOUT) - 1;
		if (_idx < 0) continue;
		draw_sprite_ext(_font, _idx, _x + (_i - 1) * _cw * _s, _y, _s, _s, 0, (_col < 0 ? c_white : _col), 1);
	}
	if (_col < 0) pal_swap_reset();
}

/// @description  tw_toast_draw() -- call once per frame from Draw GUI End.
function tw_toast_draw() {
	tw_toast_legacy_poll();
	if (!variable_global_exists("tw_toasts")) return;
	var _n = array_length(global.tw_toasts);
	if (_n == 0) return;

	var _gh = display_get_gui_height(); if (_gh <= 0) _gh = 240;
	var _s  = max(1, floor(_gh / 240));            // 1 at the default GUI, 4 on a 1080p takeover
	var _font = global.dl_game_font[| global.game_font_idx];
	var _cw = sprite_get_width(_font) * _s;
	var _gap = 3 * _s;
	var _x0 = 8 * _s;
	// TOP-LEFT (owner 2026-09-16): toasts used to stack UPWARD from the bottom edge.
	// They now anchor near the top-left, below the HUD bar, and stack DOWNWARD.
	// 12-25: at most tw_toast_max (2) at a time, the oldest on top; newer ones wait up to 5 s for a place
	// and the plates that are up make room after 1.5 s.
	var _yt = 20 * _s;                             // top edge of the first plate

	var _pa = draw_get_alpha(); var _pc = draw_get_colour();
	var _slot = 0;
	var _stack_y = _yt;   // plates stack downward from here, each by its own height
	for (var _i = 0; _i < array_length(global.tw_toasts); _i++)
	{
		var _e = global.tw_toasts[_i];
		// LIVE SETTINGS (v2.1.4): re-read the player's toast setting every frame, so a type switched
		// OFF clears its plates at once and a changed hold time applies to plates already showing.
		var _ecat  = variable_struct_exists(_e, "cat") ? _e.cat : tw_toast_cat(_e.kind);
		var _esecs = tw_toast_secs_get(_ecat);
		if (_esecs <= 0) { array_delete(global.tw_toasts, _i, 1); _i--; continue; }
		var _efps = game_get_speed(gamespeed_fps); if (_efps <= 0) _efps = 60;
		_e.life = max(30, round(_esecs * _efps));
		if (_slot >= global.tw_toast_max)
		{
			if (++_e.wait > 300 && _ecat != "egg" && _ecat != "system") { array_delete(global.tw_toasts, _i, 1); _i--; }
			continue;
		}
		_e.age++;
		if (array_length(global.tw_toasts) > global.tw_toast_max && _e.age > 90 && _e.age < _e.life - 10) _e.age = _e.life - 10;
		if (_e.age >= _e.life) { array_delete(global.tw_toasts, _i, 1); _i--; continue; }

		var _IN = 12, _OUT = 10;
		var _prog = 1;
		if (_e.age <= _IN) _prog = _e.age / _IN;
		else if (_e.age >= _e.life - _OUT) _prog = max(0, (_e.life - _e.age) / _OUT);
		var _ease = _prog * _prog * (3 - 2 * _prog);

		var _t1 = _e.title, _t2 = _e.title2;
		if (_e.num > 1) { if (_t2 != "") _t2 += " X" + string(_e.num); else _t1 += " X" + string(_e.num); }
		var _rows = 1 + (_e.title2 != "" ? 1 : 0) + (_e.sub != "" ? 1 : 0);
		var _ph   = (_rows <= 2 ? 24 : 33) * _s;
		var _tw = max(string_length(_t1), string_length(_t2), string_length(_e.sub)) * _cw;
		var _pw = max(112 * _s, _tw + 30 * _s);
		var _x = round(-_pw + (_x0 + _pw) * _ease);
		_e.y = (_e.y < 0) ? _stack_y : lerp(_e.y, _stack_y, 0.25);   // moves up when the one above leaves
		var _y = round(_e.y);
		_stack_y += _ph + _gap;
		var _col = tw_toast_kind_colour(_e.kind);

		draw_set_alpha(0.86); draw_set_colour(c_black);
		draw_rectangle(_x, _y, _x + _pw, _y + _ph, false);
		draw_set_alpha(0.95); draw_set_colour(_col);
		draw_rectangle(_x, _y, _x + _pw, _y + _ph, true);
		// icon tile
		draw_set_alpha(1); draw_set_colour(merge_colour(_col, c_black, 0.72));
		draw_rectangle(_x + 4 * _s, _y + 4 * _s, _x + 20 * _s, _y + 20 * _s, false);
		var _glyph = "!";
		switch (_e.kind) { case "music": _glyph = "%"; break; case "win": _glyph = "*"; break; case "warn": _glyph = "?"; break; case "info": _glyph = ":"; break; }
		tw_toast_text(_x + 8 * _s, _y + 8 * _s, _glyph, _s, _font, _col);
		// text
		var _tx = _x + 24 * _s;
		if (_rows == 1) tw_toast_text(_tx, _y + 8 * _s, _t1, _s, _font, -1);
		else
		{
			var _ty = _y + 4 * _s;
			tw_toast_text(_tx, _ty, _t1, _s, _font, -1); _ty += 9 * _s;
			if (_t2 != "") { tw_toast_text(_tx, _ty, _t2, _s, _font, -1); _ty += 9 * _s; }
			if (_e.sub != "")    tw_toast_text(_tx, _ty, _e.sub, _s, _font, -2);
		}
		// drain bar
		var _frac = clamp(1 - _e.age / _e.life, 0, 1);
		draw_set_alpha(0.95); draw_set_colour(_col);
		draw_rectangle(_x, _y + _ph - 2 * _s, _x + _pw * _frac, _y + _ph, false);
		_slot++;
	}
	draw_set_alpha(_pa); draw_set_colour(_pc);
}

// ─── !help card (round 10c) ────────────────────────────────────────────────────
// One screen of "how chat plays" for new viewers (MrMaseTV, 09-11). !help / !cmds /
// !commands / !howto arm global.tw_help_timer; tw_help_draw() paints a panel top-centre
// for 8 s in the sprite font. Content is a fixed list, grouped, so it stays readable.

/// @description  tw_halloween() -- Halloween week (owner 10-28: "it's October, we need to add some of our
/// own dark Halloween easter eggs"). True Oct 24-31 and Nov 1 (a Friday stream runs past midnight), or
/// whatever twitch_config.txt says: halloween=1 forces it on (testing / a late party), halloween=0 off,
/// anything else = the calendar.
function tw_halloween() {
	// the HALLOWEEN row comes first: ON always, OFF never; AUTO = the chat settings file, then the date
	if (variable_global_exists("halloween_mode") && global.halloween_mode == 1) return true;
	if (variable_global_exists("halloween_mode") && global.halloween_mode == 2) return false;
	if (variable_global_exists("tw_halloween_force"))
	{
		if (global.tw_halloween_force == 1) return true;
		if (global.tw_halloween_force == 0) return false;
	}
	var _t = halloween_date(), _m = _t[0], _d = _t[1];
	return (_m == 10 && _d >= 24) || (_m == 11 && _d == 1);
}

/// @description  halloween_date() -- [month, day]; the self-test may stand in another day (global.tws_date)
function halloween_date() {
	if (variable_global_exists("tws_date") && is_array(global.tws_date)) return global.tws_date;
	return [current_month, current_day];
}

/// @description  halloween_refresh() -- the big event, from the HALLOWEEN row (0 AUTO, 1 ON, 2 OFF).
/// AUTO = October 31. Worked out again at every room start, so a game left running over midnight follows.
function halloween_refresh() {
	if (!variable_global_exists("halloween_mode")) global.halloween_mode = 0;
	var _t = halloween_date();
	global.Halloween1_enabled = (global.halloween_mode == 1) || (global.halloween_mode == 0 && _t[0] == 10 && _t[1] == 31);
}

function tw_help_show(_cat = "") {
	global.tw_help_timer = 480;
	global.tw_help_cat   = tw_help_cat_canon(_cat);
	// 12-25: one page in three gets a joke row at the bottom (not the two pages that fill the screen).
	// Picked here: tw_help_draw runs every frame.
	global.tw_help_foot  = "";
	if (global.tw_help_cat != "" && global.tw_help_cat != "mobs" && global.tw_jokes_mode > 0 && irandom(2) == 0)
	{
		var _fl = ["THIS CARD BLOCKS THE VIEW. SORRY LANE.", "8 SECONDS. READ FAST. LANE WONT.", "HE CAN HEAR YOU TYPING.", "TYPE RESPONSIBLY."];
		if (global.tw_help_cat == "hurt")  array_push(_fl, "THIS IS NOT A TO-DO LIST.");
		if (global.tw_help_cat == "chaos") array_push(_fl, "EVERY WORD HERE HAS KILLED HIM ONCE.");
		global.tw_help_foot = tw_pick(_fl);
	}
}

/// @description  tw_help_cat_canon(word) -> "help" / "hurt" / "chaos" / "mobs" / "fun" / "rl" / "mods", or "" (the full card).
/// 09-30 review: the full card is ~50 verbs on one screen; "!help hurt" pages it.
function tw_help_cat_canon(_w) {
	switch (string_lower(tw_trim(string(_w))))
	{
		case "help": case "heal": case "good": case "nice": case "helpful":       return "help";
		case "hurt": case "bad": case "evil": case "damage": case "hostile":     return "hurt";
		case "chaos": case "screen": case "troll": case "controls":              return "chaos";
		case "mobs": case "mob": case "enemies": case "enemy": case "spawn":     return "mobs";
		case "fun": case "meta": case "jokes": case "misc":                      return "fun";
		case "rl": case "rocket": case "rocketleague": case "quickchat":         return "rl";
		case "mods": case "mod": case "vote": case "ignore":                      return "mods";
	}
	return "";
}

/// @description  tw_help_line(verb) -- the one !help row that documents a verb ("" if none).
/// Scans every category page for a row that carries "!VERB" as a whole token, so a shared
/// row ("!PROTECT !REFLECT !JUMP !LIFE !FIRE") answers for any verb on it. Used by the
/// first-use hint in twitch_apply (10-09 VOD: "I don't know what Cat Slap does").
function tw_help_line(_verb) {
	var _cats = ["help", "hurt", "chaos", "mobs", "fun", "rl", "mods"];
	var _key  = " !" + string_upper(string(_verb)) + " ";
	for (var _c = 0; _c < array_length(_cats); _c++)
	{
		var _rows = tw_help_rows(_cats[_c]);
		if (!is_array(_rows)) continue;
		for (var _r = 1; _r < array_length(_rows); _r++)   // row 0 is the page title
		{
			var _row = string(_rows[_r]);
			if (string_pos(_key, " " + _row + " ") > 0) return _row;
		}
	}
	return "";
}

/// @description  tw_help_rows(cat) -- the rows of one category page (verb + what it does), or the full card.
/// Rows are at most 40 chars (8 px sprite font on a 320 px GUI) and use only FONT_LAYOUT glyphs
/// (no < > [ ] =): "N" or "S" after a verb means an optional number / seconds.
function tw_help_rows(_cat) {
	switch (_cat)
	{
		case "help": return [
			"HELP THE RUNNER       (!HELP HURT NEXT)",
			"!HEAL N    FULL HP, OR N QUARTER BOXES",
			"!MP N      FULL MP, OR N POINTS",
			"!REFILL    FULL HP AND MP   !1UP  A LIFE",
			"!INVULN S  BRIEF INVINCIBILITY",
			"!LINK      END A CHAT CHICKEN EARLY",
			"!PROTECT !REFLECT !JUMP !LIFE !FIRE",
			"!THUNDER   CAST THAT SPELL FOR REAL"
		];
		case "hurt": return [
			"HURT THE RUNNER      (!HELP CHAOS NEXT)",
			"!HURT N    N QUARTER BOXES, NEVER LETHAL",
			"!DRAIN N   DRAIN MAGIC",
			"!POISON    SLOW LETHAL DRIP",
			"!CURSE     SLOW DRIP, STOPS AT 1 HP",
			"!ATTRITION LIFE DRIPS, NEVER KILLS",
			"!TAX N     TAKE 10% (OR N%) OF YOUR XP",
			"!DMGUP  2X DAMAGE  !BEEF  2X HP+DMG, BIG",
			"!STEAL     BORROW ONE OF YOUR ITEMS",
			"!CATSLAP  3 SLAPS THAT KNOCK LINK AROUND"
		];
		case "chaos": return [
			"CHAOS, ALL TIMED      (!HELP MOBS NEXT)",
			"!SPEED !SLOW   FAST OR MARSH LEGS",
			"!SHRINK !GROW  TINY OR HUGE LINK",
			"!FLIP  MIRROR  !CONFUSE  SWAP LEFT/RIGHT",
			"!DISORIENT  ALSO UP/DOWN   !PARTY  BOTH",
			"!DISCO !SHAKE !DARK  COLOURS/SHAKE/DARK",
			"!ICE  SLIPPY FLOOR  !MOON  LOW GRAVITY",
			"!ROOT  NO WALK/JUMP  !STASIS S  FREEZE",
			"!DENY MOVE S  LOCK A MOVE  !UNDENY",
			"!GHOST  INVISIBLE MOBS  !FLASHBANG",
			"!ADHD S  NO STOPPING   !RUST  SWORD -2",
			"ADD SECONDS: !SLOW 20  (5 TO 60)"
		];
		case "mobs": return [
			"MOBS / DUNGEON MASTER  (!HELP FUN NEXT)",
			"!SPAWN ENEMY N  UP TO 6. BLUE: STRONG.",
			"DAIRA MOBLIN GRUNT GORIYA ZORA STALFOS",
			"BOT BAT ATTA MYU ANERU BAGIN BLOOBY BOON",
			"BUBBLE DEELER DOOMKNOCKER FOKKA GERU",
			"IRONKNUCKLE LOWDER MAGNOT MAGO MAU RA",
			"OCTOROK TEKTITE WIZARD WOSU EYENOCC ...",
			"!SPAWN RANDOM   !SLIMED RANK SECS  RAIN",
			"!SWARM N   RANDOM PACK   !FLAME  HECKLER",
			"!AMBUSH N  OVERWORLD BLOBS HUNT YOU",
			"!PRISON  LOCKED ROOM, 3 WAVES",
			"!BOULDER N  ROCKS BLOCK YOUR PATH",
			"!FLUTE  WARP TO A TOWN YOU VISITED",
			"!FREEZE S  FREEZE MOBS   !SMITE  KILL EM",
			"!CRUSH  BLOCK FROM ABOVE !ARISE  CHICKEN",
			"!RESHUFFLE  REROLL ENEMY RANDO",
			"!CHALLENGE  FLIP, 4 HEARTS, NO HELP,",
			"            FOR THE WHOLE PALACE",
			"BOSSES: NEVER FROZEN, SMITED, GHOSTED"
		];
		case "fun": return [
			"FUN / META               (!HELP RL NEXT)",
			"!MUSIC NAME  PLAY IT    !NP  WHATS ON",
			"!METH  MOON+JUMP+SPEED  !QUANTUMENTANGLE",
			"!FATALITY !FRIENDSHIP !FLAWLESS  SPLASH",
			"!TOASTY  A GUARANTEED TOASTY  30",
			"!SUGGEST IDEA  LOG IT FOR THE DEV",
			"!POINTS  BALANCE   !TOP  RICHEST CHAT",
			"!KILLS  WHO KILLED THE RUNNER MOST",
			"!VOTE X Y S  CHAT PICKS ONE OF TWO",
			"!BET WIN N  ON THE BOSS: WIN 2X",
			"  FLAWLESS 5X  DEATH 3X  (AT A BOSS)",
			"!BOUNTY MOB N  2X ON ITS NEXT KILL",
			"!TRICKORTREAT GAMBLE  !HAUNT (HALLOWEEN)",
			"!VERSION  BUILD   !HELP PAGE  THIS CARD"
		];
		case "rl": return [
			"ROCKET LEAGUE QUICK CHAT (PLATES, FREE)",
			"!NICESHOT !WHATASAVE !CALCULATED",
			"!SAVAGE !CLOSEONE !OKAY !FAKING",
			"!GG !EZ !WOW !NOPROBLEM !THANKS",
			"!TAKETHESHOT !NEEDBOOST !THISISRL !OMG",
			"!MYBAD !SORRY !HOLYCOW !SICK !IGOTIT",
			"SAME PLATE 3X IN 6S MUTES CHAT 4S."
		];
		case "mods": return [
			"MODS AND THE STREAMER",
			"!IGNORE NAME    MUTE THEM FOR EVERYTHING",
			"!UNIGNORE NAME  LET THEM PLAY AGAIN",
			"MODS SKIP BOTH COOLDOWNS",
			"!VOTE X Y S  ANYONE CAN START ONE:",
			"  TYPE X OR Y (OR 1 / 2) TO VOTE,",
			"  THE WINNER FIRES WHEN TIME IS UP"
		];
	}
	return [
		"HOW CHAT PLAYS: TYPE !WORD    V" + ZALIA_VERSION,
		"HELP  !HEAL !MP !REFILL !1UP !FAIRY",
		"      !PROTECT !REFLECT !INVULN !LINK",
		"HURT  !HURT !DRAIN !POISON !TAX !DMGUP",
		"      !ATTRITION !CURSE !STEAL !CATSLAP",
		"CHAOS !SLOW !SPEED !FLIP !CONFUSE !DARK",
		"      !SHAKE !DISCO !MOON !ICE !ROOT",
		"      !DENY !UNDENY !STASIS !DISORIENT",
		"      !FLASHBANG",
		"MOBS  !SPAWN !SWARM !FREEZE !SMITE",
		"      !FLAME !ARISE !CUCCO !CHALLENGE",
		"      !SLIMED !RUST !ADHD !PARTY",
		"FUN   !NP !SUGGEST !METH !FATALITY",
		"      !QUANTUMENTANGLE !HELP !POINTS",
		"      !GHOST !CRUSH !RESHUFFLE !KILLS",
		"      !TRICKORTREAT !HAUNT  (HALLOWEEN)",
		"      !VOTE A B !TOP !IGNORE (MODS)",
		// round 11 quick chat. Two rows, not one: the card is a fixed 8 px sprite font and the
		// widest row it can hold is ~41 characters before it runs off a 320 px GUI.
		"RL    !NICESHOT !WHATASAVE !CALCULATED",
		"      !GG !EZ !WOW !SAVAGE !OKAY !THANKS",
		"ADD A NUMBER FOR SECONDS: !SLOW 20",
		"MORE: !HELP HURT/CHAOS/MOBS/FUN/RL/MODS"
	];
}

function tw_help_draw() {
	if (!variable_global_exists("tw_help_timer") || global.tw_help_timer <= 0) return;
	// chat asked for it, so it follows the CHAT TOASTS setting: OFF = no card (v2.1.4)
	if (tw_toast_secs_get("chat") <= 0) { global.tw_help_timer = 0; return; }
	global.tw_help_timer--;
	var _rows = tw_help_rows(variable_global_exists("tw_help_cat") ? global.tw_help_cat : "");
	if (variable_global_exists("tw_help_foot") && global.tw_help_foot != "") array_push(_rows, global.tw_help_foot);
	var _gw = display_get_gui_width();  if (_gw <= 0) _gw = 320;
	var _gh = display_get_gui_height(); if (_gh <= 0) _gh = 240;
	var _s  = max(1, floor(_gh / 240));
	var _font = global.dl_game_font[| global.game_font_idx];
	var _cw = sprite_get_width(_font) * _s;
	var _lh = 10 * _s;
	var _maxc = 0;
	for (var _i = 0; _i < array_length(_rows); _i++) _maxc = max(_maxc, string_length(_rows[_i]));
	var _pw = _maxc * _cw + 12 * _s;
	var _ph = array_length(_rows) * _lh + 12 * _s;
	var _x = round((_gw - _pw) * 0.5);
	var _y = 48 * _s;
	var _fade = min(1, global.tw_help_timer / 20);
	var _pa = draw_get_alpha(); var _pc = draw_get_colour();
	draw_set_alpha(0.9 * _fade); draw_set_colour(c_black);
	draw_rectangle(_x, _y, _x + _pw, _y + _ph, false);
	draw_set_alpha(_fade); draw_set_colour(make_colour_rgb(60, 188, 252));
	draw_rectangle(_x, _y, _x + _pw, _y + _ph, true);
	draw_set_alpha(_fade);
	for (var _r = 0; _r < array_length(_rows); _r++)
		tw_toast_text(_x + 6 * _s, _y + 6 * _s + _r * _lh, _rows[_r], _s, _font, (_r == 0) ? -1 : -2);
	draw_set_alpha(_pa); draw_set_colour(_pc);
}

// ─── EFFECT TIMERS strip (09-30 review) ─────────────────────────────────────────
// Lane 09-25: "It's still ice floor from before ... wasn't expecting the ice floor to stick".
// Top-right, one row per running chat effect with the seconds it has left, plus the live
// tally of a !vote. Entries are tagged .verb / .who by twitch_apply's epilogue. Rows with an
// open-ended timer (!challenge) show no number. EFFECT TIMERS row on the TWITCH page.
function tw_effects_draw() {
	if (variable_global_exists("tw_effects_hud") && !global.tw_effects_hud) return;
	var _rows = [];
	var _vl = tw_vote_line();
	if (_vl != "") array_push(_rows, { text : _vl, kind : "chat" });

	if (variable_global_exists("tw_active") && is_array(global.tw_active))
	{
		var _seen = [];
		for (var _i = 0; _i < array_length(global.tw_active); _i++)
		{
			var _e = global.tw_active[_i];
			if (!is_struct(_e) || !variable_struct_exists(_e, "verb")) continue;
			var _label = string_upper(string(_e.verb));
			var _fr    = variable_struct_exists(_e, "frames") ? _e.frames : 0;
			var _found = -1;
			for (var _j = 0; _j < array_length(_seen); _j++) if (_seen[_j].label == _label) { _found = _j; break; }
			if (_found < 0) array_push(_seen, { label : _label, frames : _fr });
			else _seen[_found].frames = max(_seen[_found].frames, _fr);
		}
		for (var _k = 0; _k < array_length(_seen) && array_length(_rows) < 7; _k++)
		{
			var _sc = _seen[_k];
			var _t  = _sc.label + ((_sc.frames > 36000) ? "" : " " + string(ceil(_sc.frames / 60)) + "S");
			array_push(_rows, { text : _t, kind : "warn" });
		}
	}
	if (array_length(_rows) == 0) return;

	var _gw = display_get_gui_width();  if (_gw <= 0) _gw = 320;
	var _gh = display_get_gui_height(); if (_gh <= 0) _gh = 240;
	var _s  = max(1, floor(_gh / 240));
	var _font = global.dl_game_font[| global.game_font_idx];
	var _cw = sprite_get_width(_font) * _s;
	var _lh = 10 * _s;
	var _y  = 20 * _s;                       // same top edge as the toast stack, opposite corner
	var _pa = draw_get_alpha(); var _pc = draw_get_colour();
	for (var _r = 0; _r < array_length(_rows); _r++)
	{
		var _row = _rows[_r];
		var _w = string_length(_row.text) * _cw;
		var _x = _gw - 6 * _s - _w;
		draw_set_alpha(0.7); draw_set_colour(c_black);
		draw_rectangle(_x - 3 * _s, _y - 2 * _s, _x + _w + 2 * _s, _y + _lh - 3 * _s, false);
		draw_set_alpha(1);
		tw_toast_text(_x, _y, _row.text, _s, _font, (_row.kind == "chat") ? tw_toast_kind_colour("chat") : -1);
		_y += _lh;
	}
	draw_set_alpha(_pa); draw_set_colour(_pc);
}

// ─── rolling checkpoints (round 10d) ───────────────────────────────────────────
// Lane 09-11 (1:51:50): "spit out a save every 60 seconds into a folder, I'll delete
// it manually... or every time I get an item or a level up". The save SLOT is left
// exactly as the game last saved it: tw_checkpoint() asks file_save() to write the live
// state to checkpoints\SaveFile_N_<stamp>.txt instead of the slot (its third argument), so
// neither the slot nor the rando data/spoiler files are touched. Restoring =
// copy a checkpoint over SaveFile_N.txt in %LOCALAPPDATA%\ZALiA while the game is
// closed (README.txt in the folder says so). Newest 30 are kept.

function tw_checkpoint(_why) {
	if (!instance_exists(f) || f.file_num < 1) return false;
	if (!variable_global_exists("tw_autosave") || !global.tw_autosave) return false;
	var _slot_name = f.dl_file_names[| f.file_num - 1];
	var _slot_path = working_directory + _slot_name;
	if (!file_exists(_slot_name)) return false;

	var _dir = working_directory + "checkpoints";
	if (!directory_exists(_dir)) directory_create(_dir);
	var _stamp = string(current_year) + string_replace_all(string_format(current_month, 2, 0), " ", "0")
		+ string_replace_all(string_format(current_day, 2, 0), " ", "0") + "_"
		+ string_replace_all(string_format(current_hour, 2, 0), " ", "0")
		+ string_replace_all(string_format(current_minute, 2, 0), " ", "0")
		+ string_replace_all(string_format(current_second, 2, 0), " ", "0");
	var _prefix = f.dl_FILE_NAME_PREFIX[| f.file_num - 1];
	var _dest = _dir + "\\" + _prefix + "_" + _stamp + "_" + string(_why) + ".txt";
	file_save(f.file_num, false, _dest);   // live state -> the checkpoint file only (file_save's 3rd argument)

	// folder note + prune to the newest 30 of this slot
	var _readme = _dir + "\\README.txt";
	if (!file_exists("checkpoints\\README.txt"))
	{
		var _rf = file_text_open_write(_readme);
		if (_rf != -1)
		{
			file_text_write_string(_rf, "ZALiA rolling checkpoints (every 60 s of play, every item, every level-up)."); file_text_writeln(_rf);
			file_text_write_string(_rf, "To restore: close the game, copy one of these over SaveFile_N.txt one folder up, start the game."); file_text_writeln(_rf);
			file_text_write_string(_rf, "Delete anything you do not need. The game keeps the newest 30 per slot."); file_text_writeln(_rf);
			file_text_close(_rf);
		}
	}
	var _names = [];
	var _fn = file_find_first(_dir + "\\" + _prefix + "_*.txt", 0);
	while (_fn != "") { array_push(_names, _fn); _fn = file_find_next(); }
	file_find_close();
	array_sort(_names, true);
	while (array_length(_names) > 30) { file_delete(_dir + "\\" + _names[0]); array_delete(_names, 0, 1); }

	global.tw_ckpt_last  = current_time;
	global.tw_ckpt_count = (variable_global_exists("tw_ckpt_count") ? global.tw_ckpt_count : 0) + 1;
	if (DEV) show_debug_message("[CKPT] " + _dest);
	return true;
}

/// @description  tw_checkpoint_tick() -- called from twitch_tick every frame. 60 s of live play,
/// an item bit change, or the level-up flag makes a checkpoint. Never in menus, cutscenes,
/// transitions, the title or the death screen.
function tw_checkpoint_tick() {
	if (!variable_global_exists("tw_autosave") || !global.tw_autosave) return;
	if (!instance_exists(f) || !instance_exists(g) || f.file_num < 1) return;
	if (g.room_type == "B") return;
	if (g.gui_state != g.gui_state_NONE || g.cutscene || g.ChangeRoom_timer > 0) return;
	if (!instance_exists(global.pc)) return;
	// Compare OWNED bits: a chat !steal flips a bit at runtime and would otherwise fire an
	// "item" checkpoint the same frame (file_save folds the stolen bits back in too).
	var _items_owned = f.items | ((variable_global_exists("tw_stolen") && is_numeric(global.tw_stolen)) ? global.tw_stolen : 0); // is_numeric: tw_stolen is an int64 after "|="
	if (!variable_global_exists("tw_ckpt_items")) { global.tw_ckpt_items = _items_owned; global.tw_ckpt_frames = 0; }
	if (!variable_global_exists("tw_ckpt_due")) global.tw_ckpt_due = "";
	var _why = "";
	if (_items_owned != global.tw_ckpt_items) { global.tw_ckpt_items = _items_owned; _why = "item"; }
	if (global.tw_ckpt_due != "") { _why = global.tw_ckpt_due; global.tw_ckpt_due = ""; }
	global.tw_ckpt_frames++;
	if (_why == "" && global.tw_ckpt_frames >= 3600) _why = "timer";
	if (_why == "") return;
	global.tw_ckpt_frames = 0;
	tw_checkpoint(_why);
}

// ─── reflect hint (round 10f) ──────────────────────────────────────────────────
// Lane 09-11 (2:43:22): "what's the point in going into dungeons if at the end I get to
// the reflect boss and can't kill him". Carock (Maze Island palace, dungeon 4) is the only
// boss that needs REFLECT. Say so on the way in, and again when the fight starts.
function tw_reflect_hint(_where) {
	if (!instance_exists(f)) return;
	if (f.spells & SPL_RFLC) return;
	if (!variable_global_exists("tw_reflect_hint_time")) global.tw_reflect_hint_time = -100000;
	if (current_time - global.tw_reflect_hint_time < 20000) return;   // not twice in 20 s
	global.tw_reflect_hint_time = current_time;
	var _rh = (_where == "boss") ? tw_pick_pair([["CAROCK NEEDS REFLECT", "YOU DONT HAVE IT. HE WONT DIE."], ["CAROCK NEEDS REFLECT", "LANE. READ THIS ONE. PLEASE."], ["NO REFLECT. NO KILL.", "CAROCK ONLY DIES TO REFLECT."]])
	                             : tw_pick_pair([["THIS PALACE ENDS IN CAROCK", "NEEDS REFLECT. YOU HAVE NONE."], ["CAROCK IS AT THE END", "NO REFLECT. TURN AROUND."], ["THIS PALACE WANTS REFLECT", "YOU DO NOT HAVE IT. YET."]]);
	tw_toast_push(_rh[0], _rh[1], "warn");
}

// ─── item jingle (round 10h, owner's idea: the OG Zelda item fanfare) ──────────
/// @description  item_get_jingle(theme_key) -- main items play the Zelda 1 item-acquire jingle
/// (mus_Z1_Get_Item_1a) when global.tw_loz_jingle is on, else the theme's own.
/// WRONG-SOUND FIX (owner 2026-09-16): the toggle used snd_LoZ_ItemGet (a 3.0s rip that was
/// the wrong item-acquire cue). mus_Z1_Get_Item_1a is the actual Zelda 1 "got item" fanfare
/// (~1.4s) and is already in the project. Fall back to the old asset only if it's missing.
function item_get_jingle(_theme_key) {
	if (variable_global_exists("tw_loz_jingle") && global.tw_loz_jingle)
	{
		var _s = asset_get_index("mus_Z1_Get_Item_1a");
		if (_s == -1) _s = asset_get_index("snd_LoZ_ItemGet");
		// same call shape as the theme fanfare: the audiogroup_mus branch stops the room music,
		// plays the stinger, and Audio_update_2 resumes the area track afterwards
		if (_s != -1 && audio_exists(_s)) { aud_play_sound(_s, -1, false, -1, _theme_key); return; }
	}
	aud_play_sound(get_audio_theme_track(_theme_key), -1, false, -1, _theme_key);
}

// ---- joke picks (2026-12-25: the rest of the joke lines) ---------------------------------
/// @description  tw_pick(arr) -- one random entry of an array ("" for an empty one)
function tw_pick(_arr) {
	var _n = array_length(_arr);
	if (_n <= 0) return "";
	return _arr[irandom(_n - 1)];
}

/// @description  tw_pick_main(arr) -- entry 0 half the time, else any entry. Entry 0 is today's text,
/// so the plate people know stays the usual one (it shows 1/2 + 1/(2n) of the time).
function tw_pick_main(_arr) {
	var _n = array_length(_arr);
	if (_n <= 0) return "";
	return (irandom(1) == 0) ? _arr[0] : _arr[irandom(_n - 1)];
}

/// @description  tw_pick_pair(arr) -- the same for [title, small line] pairs: entry 0 half the time.
function tw_pick_pair(_arr) {
	return (irandom(1) == 0) ? _arr[0] : _arr[irandom(array_length(_arr) - 1)];
}

/// @description  tw_toast_tail_fits(line, tail) -- true when a legacy toast line still shows the whole
/// tail ("  (NICE)" ...) after tw_toast_push() has wrapped it: 26 letters a title row, wrap at the last
/// space in letters 11..26, second row 26 letters. Mirrors the wrap in tw_toast_push().
function tw_toast_tail_fits(_line, _tail) {
	var _p    = string_pos(" -> ", _line);
	var _body = tw_toast_clean((_p > 0) ? string_delete(_line, 1, _p + 3) : _line);
	var _t    = tw_toast_clean(_body + _tail);
	if (string_length(_t) <= 26) return true;
	var _cut = 26;
	while (_cut > 10 && string_char_at(_t, _cut) != " ") _cut--;
	if (_cut <= 10) return false;                          // no space to wrap at: the plate would be cut
	if (_cut > string_length(_body) + 2) return false;     // the wrap would fall inside the tail
	return (string_length(tw_trim(string_delete(_t, 1, _cut))) <= 26);
}

/// @description  tw_verb_quip(verb) -- a quip for a command whose plate is only its own word, or "".
function tw_verb_quip(_v) {
	switch (_v) {
		case "heal": { static _heal = ["HEAL. you are welcome.", "HEAL. say thank you."]; return tw_pick(_heal); }
		case "mp": { static _mp = ["MP. cast something."]; return tw_pick(_mp); }
		case "invuln": { static _invuln = ["INVULN. go. go now.", "INVULN. briefly a god."]; return tw_pick(_invuln); }
		case "hurt": { static _hurt = ["HURT. nothing personal.", "HURT. it is personal."]; return tw_pick(_hurt); }
		case "drain": { static _drain = ["DRAIN. no spells for you.", "DRAIN. chat taketh away."]; return tw_pick(_drain); }
		case "poison": { static _poison = ["POISON. walk it off.", "POISON. tick tock."]; return tw_pick(_poison); }
		case "curse": { static _curse = ["CURSE. not lethal. mostly."]; return tw_pick(_curse); }
		case "slow": { static _slow = ["SLOW. swamp legs.", "SLOW. take your time."]; return tw_pick(_slow); }
		case "flip": { static _flip = ["FLIP. mirror mode."]; return tw_pick(_flip); }
		case "confuse": { static _confuse = ["CONFUSE. left is right."]; return tw_pick(_confuse); }
		case "party": { static _party = ["PARTY. everybody dance!"]; return tw_pick(_party); }
		case "disco": { static _disco = ["DISCO. stayin alive.", "DISCO. it is 1977."]; return tw_pick(_disco); }
		case "shake": { static _shake = ["SHAKE. not stirred."]; return tw_pick(_shake); }
		case "dark": { static _dark = ["DARK. bring a candle."]; return tw_pick(_dark); }
		case "ice": case "icefloor": { static _ice = ["ICE. slide to the left."]; return tw_pick(_ice); }
		case "moon": { static _moon = ["MOON. one small step."]; return tw_pick(_moon); }
		case "root": { static _root = ["ROOT. stay.", "ROOT. you are a tree now."]; return tw_pick(_root); }
		case "smite": { static _smite = ["SMITE. problem solved.", "SMITE. chat giveth."]; return tw_pick(_smite); }
		case "flame": case "heckler": { static _flame = ["FLAME. it has opinions."]; return tw_pick(_flame); }
	}
	return "";
}

/// @description  tw_number_tail(n) -- the nod after a plate for a number chat likes to type ("" = none).
function tw_number_tail(_amt) {
	switch (_amt)
	{
		case 69: case 420: return "  (NICE)";
		case 404:          return "  (NOT FOUND)";
		case 666:          return "  (METAL)";
		case 1337:         return "  (LEET)";
		case 42:           return "  (THE ANSWER)";
	}
	return (_amt > 9000) ? "  (OVER 9000)" : "";
}
