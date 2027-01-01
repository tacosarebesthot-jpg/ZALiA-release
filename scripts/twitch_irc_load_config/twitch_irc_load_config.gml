/// @description  twitch_irc_load_config() -- read the user's Twitch connection settings.
// ============================================================================
// TWITCH IRC (no-bot mode) -- CONFIG LOADER.
//
// Reads a plain "key=value" text file the USER creates at:
//     working_directory + "twitch_config.txt"   (== %LOCALAPPDATA%\ZALiA\twitch_config.txt)
//
// Recognised keys (one per line, case-insensitive key, '#' or '//' = comment line):
//     token=oauth:xxxxxxxxxxxxxxxxxxxxxxxxxxxxx   (chat OAuth token; "oauth:" optional)
//     user=yourbotname                            (the login nick)
//     channel=yourchannel                         (channel to join; leading '#' optional)
//     cooldown=600                                (OPTIONAL global anti-spam cooldown, FRAMES)
//     effect_secs=10                              (OPTIONAL default effect duration, SECONDS --
//                                                  what OPTIONS > TWITCH and the web companion
//                                                  both save via twitch_config_save()/"/twitch/save")
//
// NEVER hardcodes a token -- the user supplies their own. If the file is missing
// or any required field is blank, sets global.tw_irc_status = "no config" and
// returns false (the caller then refuses to connect). Returns true when token +
// user + channel are all present.
//
// Stores into: global.tw_irc_token (BARE -- "oauth:" stripped here, re-added on send),
// global.tw_irc_user, global.tw_irc_channel, global.tw_irc_cooldown_frames.
// ============================================================================
function twitch_irc_load_config() {

	// defaults (idempotent)
	if (!variable_global_exists("tw_irc_cooldown_frames")) global.tw_irc_cooldown_frames = 600;
	if (!variable_global_exists("tw_effect_secs"))         global.tw_effect_secs         = 5;

	var _path = working_directory + "twitch_config.txt";
	file_text_recover_tmp(_path);
	if (!file_exists(_path))
	{
		global.tw_irc_status = "no config";
		return false;
	}

	var _fh = file_text_open_read(_path);
	if (_fh == -1)
	{
		global.tw_irc_status = "no config";
		return false;
	}

	var _token    = "";
	var _user     = "";
	var _channel  = "";
	var _cooldown = global.tw_irc_cooldown_frames;
	var _effect   = global.tw_effect_secs;
	var _autoconnect = (variable_global_exists("tw_irc_autoconnect") && global.tw_irc_autoconnect) ? 1 : 0;
	global.tw_chat_off = false; // chat_commands=0: the player's own OFF (tw_chat_switch_save)
	global.tw_irc_tls = false; // the file decides, every load: a removed tls= line used to leave TLS on until restart

	while (!file_text_eof(_fh))
	{
		var _line = file_text_read_string(_fh);
		file_text_readln(_fh);

		_line = tw_trim(_line);
		if (_line == "") continue;
		if (string_char_at(_line, 1) == "#")        continue; // comment
		if (string_copy(_line, 1, 2) == "//")       continue; // comment

		var _eq = string_pos("=", _line);
		if (_eq <= 1) continue; // no key, or "=value" with empty key

		var _key = string_lower(tw_trim(string_copy(_line, 1, _eq - 1)));
		var _val = tw_trim(string_copy(_line, _eq + 1, string_length(_line) - _eq));

		switch (_key)
		{
			case "token":    _token   = _val;               break;
			case "user":     _user    = _val;               break;
			case "nick":     _user    = _val;               break; // alias
			case "channel":  _channel = _val;               break;
			case "cooldown": _cooldown = tw_num(_val, 600); break;
			// Same key twitch_config_save() and the web companion's /twitch/save both
			// write. Without this case the duration they saved was silently dropped
			// on every restart and effects reverted to the 5s default.
			case "effect": case "effect_secs": _effect = tw_num(_val, _effect); break;
			// autoconnect=1: join chat on boot without touching the menu. Written by
			// twitch_config_save() when the TWITCH IRC toggle is switched ON (09-11 stream:
			// after a game restart the link stayed down for 8 min and nobody noticed).
			case "autoconnect": case "auto": _autoconnect = tw_num(_val, 0); break;
			// jokes=0/1/2: the CHAT JOKES row (twitch_jokes). Read here too so a reload
			// (menu toggle, web save) never drops it; tw_jokes_init reads it at boot.
			case "jokes": if (variable_global_exists("tw_jokes_mode")) global.tw_jokes_mode = clamp(tw_num(_val, 1), 0, 2); break;
			case "autosave": global.tw_autosave = (tw_num(_val, 1) != 0); break;
			// rl=0/1: the ROCKET LEAGUE row (round 11). Read here as well as in tw_jokes_init so
			// a reload after a menu toggle or a web save never drops it.
			case "rl": global.tw_rl = (tw_num(_val, 1) != 0); break;
			case "points": if (variable_global_exists("tw_points_on")) global.tw_points_on = (tw_num(_val, 0) != 0); break;
			// 09-30 review: per-user cooldown (FRAMES, like cooldown=), mod bypass, effect timers HUD
			case "user_cooldown": global.tw_user_cooldown_frames = clamp(floor(tw_num(_val, 1800)), 0, 7200); break;
			case "mod_bypass":    global.tw_mod_bypass  = (tw_num(_val, 1) != 0); break;
			case "effects_hud":   global.tw_effects_hud = (tw_num(_val, 1) != 0); break;
			// 10-09 VOD round: Lane's on-air asks (sound cue, first-use hint, 1up reminder), the swarm cap, Toasty
			case "cmd_sound":      global.tw_cmd_sound       = (tw_num(_val, 0) != 0); break; // default OFF since 2.1.10 (Lane 10-24 0:15:33)
			// 10-24: the two new CHAT EXTRAS rows
			case "help_card":      global.tw_help_card       = (tw_num(_val, 0) != 0); break;
			case "cmd_prices":     global.tw_cmd_prices      = (tw_num(_val, 1) != 0); break;
			case "halloween":      global.tw_halloween_force = tw_num(_val, -1); break; // 1 = on, 0 = off, else the calendar (Oct 24-31)
			case "chat_commands":  global.tw_chat_off        = (tw_num(_val, 1) == 0); break; // only the player's own switch writes it
			case "inf_lives":      global.tw_inf_lives       = (tw_num(_val, 0) != 0); break; // Lane 10-28: the life count never drops
			case "cmd_sound_name": if (string(_val) != "") global.tw_cmd_sound_name = string(_val); break;
			case "first_use_hint": global.tw_first_use_hint  = (tw_num(_val, 0) != 0); break;
			case "oneup_nudge":    global.tw_oneup_nudge_min = clamp(floor(tw_num(_val, 0)), 0, 60); break;
			case "swarm_cap":      global.tw_swarm_cap       = clamp(floor(tw_num(_val, 14)), 4, 40); break;
			// 11-08: Toasty is 1 in N now (toasty_1in=, 0 off, 2..50). An old toasty= percent line only
			// carries over as OFF (0); any other old percent is ignored and the 1-in-10 default stands.
			case "toasty":         if (floor(tw_num(_val, 50)) <= 0) global.tw_toasty_1in = 0; break;
			case "toasty_1in":     { var _t1n = clamp(floor(tw_num(_val, 10)), 0, 50); global.tw_toasty_1in = (_t1n == 1) ? 2 : _t1n; } break;
			// 10-14 fun round
			case "announcer":      global.tw_announcer       = (tw_num(_val, 1) != 0); break;
			case "bets": case "bet": global.tw_bets_on       = (tw_num(_val, 1) != 0); break;
			case "bounty":         global.tw_bounty_on       = (tw_num(_val, 0) != 0); break;
			case "challenge": case "nomercy": global.tw_challenge_on = (tw_num(_val, 1) != 0); break; // NO MERCY row, Lane 11-06
			case "fast_music": case "fastmusic": global.tw_fast_music = (tw_num(_val, 1) != 0); break; // FAST MUSIC row, 11-08
			case "kahn":           global.tw_kahn        = (tw_num(_val, 1) != 0); break; // 12-09 MK round
			case "vs_screen": case "vsscreen":     global.tw_vs_screen   = (tw_num(_val, 1) != 0); break;
			case "death_jokes": case "deathjokes": global.tw_death_jokes = (tw_num(_val, 1) != 0); break;
			case "cameo": case "cameos":           global.tw_cameo       = (tw_num(_val, 1) != 0); break;
			case "navi_voice": case "navi":        global.tw_navi_voice  = (tw_num(_val, 1) != 0); break; // 12-18 NAVI VOICE row
			case "tts":                            global.tts_on         = (tw_num(_val, 0) != 0); break; // 12-19 TEXT TO SPEECH rows
			case "tts_who":                        global.tts_who        = clamp(floor(tw_num(_val, 0)), 0, 2); break;
			case "tts_volume":                     global.tts_volume     = clamp(round(tw_num(_val, 70) / 10) * 10, 0, 100); break;
			case "tts_voice":                      global.tts_voice      = max(0, floor(tw_num(_val, 0))); break;
			case "tts_names":                      global.tts_names      = (tw_num(_val, 0) != 0); break;
			case "xmas": case "christmas":        global.tw_xmas_on     = (tw_num(_val, 1) != 0); break; // 12-16 XMAS MODE row
			case "graveyard":                      global.go_yard        = (tw_num(_val, 1) != 0); break; // 12-24 GRAVEYARD row
			case "graves_rise":                    global.go_yard_rise   = (tw_num(_val, 1) != 0); break;
			case "room_graves":                    global.tw_graves      = (tw_num(_val, 1) != 0); break; // 12-25 rows
			case "nemesis":                        global.tw_nemesis_on  = (tw_num(_val, 1) != 0); break;
			case "run_card":                       global.tw_run_card    = (tw_num(_val, 1) != 0); break;
			case "chat_mood":                      global.tw_mood_mode   = clamp(floor(tw_num(_val, 2)), 0, 2); break;
			case "popups":                         global.tw_toast_max   = clamp(floor(tw_num(_val, 2)), 1, 3); break;
			case "help_only":                      global.tw_help_only   = (tw_num(_val, 0) != 0); break; // 12-24 HELPERS ONLY row
			case "xmas_music":                     global.tw_xmas_music  = (tw_num(_val, 0) != 0); break; /* 12-18: 1 = Christmas tracks in towns + overworld */
			case "santa_sleigh": case "sleigh":    global.tw_sleigh_on   = (tw_num(_val, 1) != 0); break; // 12-16: 0 parks Santa's sleigh
			case "xmas_force":                     global.tw_xmas_force  = tw_num(_val, -1); break;        // 1 on any day, 0 off, else Dec 1 - Jan 6
			case "present_coal_1in": case "coal":  global.tw_present_coal_1in = clamp(floor(tw_num(_val, 4)), 0, 50); break;
			case "cameo_met": case "met":          global.tw_cameo_met   = (tw_num(_val, 1) != 0); break; // 12-16: Met on by default (owner saw it), 0 parks it
			case "babality":       global.tw_babality_pct    = clamp(floor(tw_num(_val, 15)), 0, 100); break;
			// tls=1: the token crosses the wire inside TLS (wss://irc-ws.chat.twitch.tv:443). Still
			// opt-in; plaintext 6667 is the default. Checked 2026-10-01 on LTS 2026: the WebSocket
			// connects and the 001 welcome arrives ("connected"). Chat commands over it not yet run live.
			case "tls": case "ssl": case "wss": global.tw_irc_tls = (tw_num(_val, 0) != 0); break;
		}
	}
	file_text_close(_fh);

	// normalise token: store BARE so twitch_irc_connect() can prepend "oauth:" cleanly
	// (accepts either "oauth:xxxx" or "xxxx" in the file).
	if (string_lower(string_copy(_token, 1, 6)) == "oauth:")
		_token = string_copy(_token, 7, string_length(_token) - 6);

	// normalise channel: strip a leading '#', lowercase (Twitch channels are lowercase).
	if (string_char_at(_channel, 1) == "#")
		_channel = string_copy(_channel, 2, string_length(_channel) - 1);
	_channel = string_lower(_channel);

	global.tw_irc_token           = _token;
	global.tw_irc_user            = string_lower(_user);
	global.tw_irc_channel         = _channel;
	// Same clamps the menu and /twitch/save apply: a hand-edited effect_secs=100000 made
	// every timed effect ~28 h (the 60 s cap in twitch_apply only covers explicit "!verb N").
	global.tw_irc_cooldown_frames = clamp(floor(_cooldown), 0, 3600);
	global.tw_effect_secs         = clamp(floor(_effect), 1, 60);

	if (_token == "" || _user == "" || _channel == "")
	{
		global.tw_irc_status = "no config";
		return false;
	}

	global.tw_irc_autoconnect = (_autoconnect != 0);
	global.tw_irc_status = "idle"; // config valid -- ready to connect
	return true;
}


/// @description  tw_chat_on_at_connect() -- a (re)connect turns chat commands on, unless the player switched
/// them off himself (chat_commands=0). VS CHAT, turned on since, still wants them.
function tw_chat_on_at_connect() {
	return !(variable_global_exists("tw_chat_off") && global.tw_chat_off)
	    || (variable_global_exists("tw_vs_mode") && global.tw_vs_mode);
}

/// @description  tw_chat_switch_save(on) -- the player's CHAT COMMANDS switch, into twitch_config.txt; every
/// other line stays as it is. A new key on purpose: old rewards=0 lines were never read by the game.
function tw_chat_switch_save(_on) {
	global.tw_chat_off = !_on;
	var _path = working_directory + "twitch_config.txt", _text = "";
	if (file_exists(_path))
	{
		var _fh = file_text_open_read(_path);
		if (_fh == -1) return false; // unreadable: do not write over the token
		while (!file_text_eof(_fh))
		{
			var _l = file_text_read_string(_fh);
			file_text_readln(_fh);
			var _eq = string_pos("=", _l);
			if (_eq > 1 && string_lower(tw_trim(string_copy(_l, 1, _eq - 1))) == "chat_commands") continue;
			_text += _l + "\r\n";
		}
		file_text_close(_fh);
	}
	return file_text_write_atomic(_path, _text + "chat_commands=" + (_on ? "1" : "0") + "\r\n");
}


/// @description  tw_trim(str) -- strip leading/trailing whitespace (space, tab, CR, LF).
/// Self-contained (no dependency on string_trim) so config parsing is robust against
/// Windows CRLF line endings and stray padding around "key = value".
function tw_trim(_s) {

	var _str = string(_s);
	var _len = string_length(_str);

	var _a = 1;
	while (_a <= _len)
	{
		var _c = string_char_at(_str, _a);
		if (_c == " " || _c == "\t" || _c == "\r" || _c == "\n") _a++;
		else break;
	}

	var _b = _len;
	while (_b >= _a)
	{
		var _c2 = string_char_at(_str, _b);
		if (_c2 == " " || _c2 == "\t" || _c2 == "\r" || _c2 == "\n") _b--;
		else break;
	}

	if (_b < _a) return "";
	return string_copy(_str, _a, _b - _a + 1);
}


/// @description  tw_irc_is_verb(name) -- true if a bare verb maps to a twitch_apply() case.
/// Gate used by twitch_irc_handle_line() so UNKNOWN "!commands" are ignored BEFORE they
/// can consume the cooldown. Mirrors the switch in twitch_apply() (aliases included).
function tw_irc_is_verb(_v) {

	// Canonicalise FIRST (the shared alias map), then check THE list (tw_verb_all).
	// v2.1.7: this used to be its own hardcoded switch AND the fuzzy matcher needed
	// the same list -- two copies guaranteed drift, so the list lives in ONE place
	// now (tw_verb_all below) and both callers read it.
	var _cv = tw_alias_verb(string_lower(string(_v)));
	return tw_verb_is_canon(_cv);
}

/// @description  tw_alias_verb(v) -- ONE alias map shared by the IRC gate and the dispatcher.
/// Pure renames only (no argument rewriting). Every name here was typed live by a real
/// chatter and died silently (CHAT_IDEAS_2026-09-10.md, vod7 09-11). Add new typos HERE,
/// never in only one of the two callers -- that split is exactly the bug this fixes.
function tw_alias_verb(_v) {

	switch (_v)
	{
		case "span":                      return "spawn";
		case "conuse": case "confiuse":   return "confuse";
		case "filp":                      return "flip";
		case "speeed":                    return "speed";
		case "huge": case "big":          return "grow";     // !big: owner + Lane 12-18 3:39 "big didn't work, it's grow"
		case "araise": case "arize": case "rise": return "arise"; // owner 12-18 3:21
		case "rooted": case "roots":      return "root";     // SivUO 12-18 0:53
		case "treasurechest": case "treasure": case "freeshit": case "magicalsurprise": case "surprise": return "present"; // Lane 12-18 0:40 "make those commands"
		case "blackout":                  return "dark";     // SivUO 12-18 2:24
		case "heylissen": case "heylistin": case "listen": return "heylisten"; // owner 12-18 1:00
		case "kahn": case "shaokahn": case "shaokhan":     return "taunt";
		case "tiny":  case "small":       return "shrink";   // !small: Gainey 09-11 2:01:16
		case "restore":                   return "refill";
		case "suggestion":                return "suggest";  // asm0deus 09-11 1:07:44 "!suggestion !meth"
		case "smith":                     return "smite";    // Gainey 09-11 1:53:32 (and Lane's "million ancient smiths" joke)
		case "poson": case "posion":      return "poison";   // Gainey 09-11 1:11:29, 1:15:40 "my god i cant type"
		case "mana":                      return "mp";       // asm0deus 09-11 2:12:40
		case "up":                        return "1up";      // Gainey 09-11 1:15:24
		case "rupees": case "rupeesteal": case "xpsteal": case "xp": case "taxes": return "tax"; // Z3 names, Z2 taxes XP
		case "doubledamage": case "dmg2": case "damageup": return "dmgup";
		case "beefup": case "beefy": case "roid": case "roids": return "beef"; // Lane 10-24 0:37:58; his 10-28 Discord ruling: double HP + bigger sprites too
		case "slime": case "slimes": case "slimerain": case "apocalypse": return "slimed"; // asm0deus 10-24 2:43:13 / 2:45:45
		case "rusty": case "rusted":      return "rust";     // asm0deus 10-24 2:49:19
		case "cantstop": case "fidget":   return "adhd";     // asm0deus 10-24 2:52:50
		case "tot": case "trick": case "treat": case "knock": case "trickortreet": return "trickortreat"; // Halloween week
		case "boo": case "spook": case "spooky": case "haunted":                   return "haunt";
		case "bleed":  case "hunger":     return "attrition";
		case "cmds": case "commands": case "howto": case "howtoplay": return "help";
		case "entangle": case "quantum": case "qe": return "quantumentangle";
		case "confuseall": case "disorientate": return "disorient";
		case "flippalace": case "nomercy": case "noreprieve": return "challenge";
		case "freezelink": case "hold": case "statis": case "stais": return "stasis";
		case "balance": case "point": case "mypoints": return "points";
		case "invisible": case "invis": case "ghosts": return "ghost";
		case "drop": case "block": case "squash": return "crush";
		case "reroll": case "reshuffleenemies": case "enemyreshuffle": case "reshuffler": return "reshuffle";
		case "poll": case "votes":                        return "vote";     // chat picks between two effects
		case "leaderboard": case "leaders": case "rich": case "richest": return "top";
		case "killers": case "blame": case "deaths": case "killcount":  return "kills";
		// round 11 RL quick chat -- the short forms chat will actually type. Deliberately NO
		// "np" alias for "noproblem": !np is already NOW PLAYING and every stream uses it.
		case "hunt": case "blobs": case "owmobs": case "overworldmobs": case "ow": return "ambush"; // 11-08 overworld blobs
		case "jail": case "lockdown": return "prison"; // Lane 11-09
		case "warp": case "teleport": case "tp": return "flute"; // Lane 11-09
		case "boulders": case "rocks": case "roadblock": case "rockwall": return "boulder"; // Lane 11-09
		case "slap": case "catslaps": case "cat_slap": return "catslap";     // Tangia's "Cat Slap"
		case "flash": case "flashbag": case "flash_bang": return "flashbang"; // Tedw3rd typed !flashbang 09-25
		case "nice":                      return "niceshot";
		case "save":                      return "whatasave";
		case "calc":                      return "calculated";
		case "close":                     return "closeone";
		case "ok":                        return "okay";
		case "fake":                      return "faking";
		case "ty":                        return "thanks";
	}
	return _v;
}


/// @description  tw_verb_all() -- THE canonical verb list, post-alias names only.
/// Single source of truth: tw_irc_is_verb gates on it and tw_fuzzy_verb suggests
/// from it. When you add a dispatch case in twitch_apply, add the name HERE.
function tw_verb_all() {
	static _all = [
		"heal","hurt","mp","drain","1up","invuln","shake","dark","music",
		"shrink","grow","slow","spell","speed","flame","heckler","spawn","swarm",
		"flip","confuse","disco","freeze","stun","smite","clearscreen",
		"curse","party","refill","arise","chicken","cucco","fairy","fary",
		"protect","prtc","shield","reflect","rflc",
		"fire","thunder","thun","enigma","spel","jump","life","summon","summ",
		"ice","icefloor","moon","root","deny","undeny",
		"poison","catslap","flashbang","suggest","steal","rob","thief","pickpocket",
		"fatality","friendship","flawless","finisher","babality","toasty","np","nowplaying","track","song","z2song","cuco", // Codex 12-16: !song was documented but dead, !cuco priced but dead
		"link","unchicken","donothing","rip","blip","coincidence","getfed",
		"tax","dmgup","attrition","meth","quantumentangle","help","challenge","disorient",
		"stasis","points","pts","bal","ghost","crush",
		"slimed","rust","adhd", // 10-24 chat !suggest round (asm0deus), approved by the owner 10-28
		"trickortreat","haunt", // Halloween week 2026
		"beef", // Lane 10-24 / 10-28: beefed-up mobs
		"present","gift","presents", // 12-16 XMAS
		"taunt","heylisten", // owner 12-18 VOD: a Shao Kahn line / a Navi line on demand
		"sleigh","santa","hohoho", // 12-16 XMAS: Santa's sleigh
		"ambush", // owner 11-06/11-08: overworld blobs hunt Link
		"prison", // Lane 11-09: locked room, 3 waves
		"flute", // Lane 11-09: warp to a visited town
		"boulder", // Lane 11-09: rock wall on the overworld
		"version","ver","build","reshuffle","gorilla",
		"vote","top","kills","bet","bounty",
		"niceshot","whatasave","calculated","savage","closeone","okay","faking","gg",
		"ez","wow","noproblem","thanks",
		"mybad","sorry","omg","holycow","sick","needboost","igotit","taketheshot","thisisrl"
	];
	return _all;
}

/// @description  tw_verb_is_canon(v) -- is v (already alias-canonicalised) a real verb?
function tw_verb_is_canon(_v) {
	var _all = tw_verb_all();
	for (var _i = 0; _i < array_length(_all); _i++)
		if (_all[_i] == _v) return true;
	return false;
}

/// @description  tw_edit_le(a, b, cap) -- Levenshtein distance with an early bail:
/// anything provably over cap returns cap+1. Inputs are tiny verb strings, so the
/// two-row DP table costs nothing even called per unknown chat message.
function tw_edit_le(_a, _b, _cap) {
	var _la = string_length(_a), _lb = string_length(_b);
	if (abs(_la - _lb) > _cap) return _cap + 1;
	var _prev = array_create(_lb + 1, 0);
	var _cur  = array_create(_lb + 1, 0);
	for (var _j = 0; _j <= _lb; _j++) _prev[@_j] = _j;
	for (var _i = 1; _i <= _la; _i++)
	{
		_cur[@0] = _i;
		var _rowmin = _i;
		var _ca = string_char_at(_a, _i);
		for (var _j = 1; _j <= _lb; _j++)
		{
			var _cost = (_ca == string_char_at(_b, _j)) ? 0 : 1;
			var _d = min(_prev[@_j] + 1, _cur[@(_j - 1)] + 1, _prev[@(_j - 1)] + _cost);
			_cur[@_j] = _d;
			if (_d < _rowmin) _rowmin = _d;
		}
		if (_rowmin > _cap) return _cap + 1;
		var _t = _prev; _prev = _cur; _cur = _t;
	}
	return _prev[@_lb];
}

/// @description  tw_fuzzy_verb(typed) -- closest canonical verb within tolerance, or "".
/// Powers the "did you mean" typo plate (stasus -> stasis, refil -> refill...). Distance
/// 1 always counts; 2 only for verbs >= 6 chars so short verbs can't false-positive on
/// each other. Returns "" for anything already real or too far from everything.
function tw_fuzzy_verb(_typed) {
	var _t = tw_alias_verb(string_lower(string(_typed)));
	if (_t == "" || tw_verb_is_canon(_t)) return "";
	var _best = "", _bestd = 99;
	var _all = tw_verb_all();
	for (var _i = 0; _i < array_length(_all); _i++)
	{
		var _d = tw_edit_le(_t, _all[_i], 2);
		if (_d < _bestd) { _bestd = _d; _best = _all[_i]; }
	}
	if (_bestd <= ((string_length(_t) >= 6) ? 2 : 1)) return _best;
	return "";
}


// ─── IGNORE LIST (09-30 review) ────────────────────────────────────────────────
// Mods (and the broadcaster) type !ignore <name>; that chatter's messages are dropped
// before anything else looks at them. Persists in ignored.txt (save area, one lowercase
// name per line) so a restart does not un-mute anyone.
function tw_ignore_load() {
	global.tw_ignored = [];
	global.tw_ignored_self = [];
	if (!file_exists("ignored.txt")) return;
	var _fh = file_text_open_read("ignored.txt");
	if (_fh == -1) return;
	while (!file_text_eof(_fh))
	{
		var _n = string_lower(tw_trim(file_text_readln(_fh)));
		// 12-19: "name self" = that chatter ignored themselves and may lift it themselves
		var _sfx = string_pos(" self", _n);
		if (_sfx > 1) { _n = string_copy(_n, 1, _sfx - 1); array_push(global.tw_ignored_self, _n); }
		if (_n != "") array_push(global.tw_ignored, _n);
	}
	file_text_close(_fh);
}

function tw_ignore_save() {
	if (!variable_global_exists("tw_ignored")) return;
	var _text = "";
	for (var _i = 0; _i < array_length(global.tw_ignored); _i++) _text += global.tw_ignored[_i] + (tw_ignore_is_self(global.tw_ignored[_i]) ? " self" : "") + "\r\n";
	file_text_write_atomic(working_directory + "ignored.txt", _text);
}

function tw_ignore_has(_who) {
	if (!variable_global_exists("tw_ignored")) tw_ignore_load();
	var _k = string_lower(string(_who));
	for (var _i = 0; _i < array_length(global.tw_ignored); _i++) if (global.tw_ignored[_i] == _k) return true;
	return false;
}

function tw_ignore_count() {
	if (!variable_global_exists("tw_ignored")) tw_ignore_load();
	return array_length(global.tw_ignored);
}

function tw_ignore_add(_who, _self = false) {
	if (tw_ignore_has(_who)) return false;
	array_push(global.tw_ignored, string_lower(string(_who)));
	if (_self) array_push(global.tw_ignored_self, string_lower(string(_who)));
	tw_ignore_save();
	return true;
}

/// @description  tw_ignore_is_self(name) -- true when that chatter put THEMSELVES on the list (12-19, owner:
/// "they need to be able to unlock themselves if they blocked themselves; if a mod did it they can't").
function tw_ignore_is_self(_who) {
	if (!variable_global_exists("tw_ignored_self")) return false;
	var _k = string_lower(string(_who));
	for (var _i = 0; _i < array_length(global.tw_ignored_self); _i++) if (global.tw_ignored_self[_i] == _k) return true;
	return false;
}

function tw_ignore_remove(_who) {
	if (!variable_global_exists("tw_ignored")) tw_ignore_load();
	var _k = string_lower(string(_who));
	for (var _i = array_length(global.tw_ignored) - 1; _i >= 0; _i--)
	{
		if (global.tw_ignored[_i] == _k)
		{
			array_delete(global.tw_ignored, _i, 1);
			for (var _j = array_length(global.tw_ignored_self) - 1; _j >= 0; _j--) if (global.tw_ignored_self[_j] == _k) array_delete(global.tw_ignored_self, _j, 1);
			tw_ignore_save(); return true;
		}
	}
	return false;
}
