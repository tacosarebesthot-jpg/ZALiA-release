// TEXT TO SPEECH (12-19): chat !say <text> read out by the Windows voice.
// zalia_tts.dll (64-bit, an Included File next to the exe; source + README in _scripts\tts_dll).
// All its COM work runs on one worker thread, so nothing here blocks the game thread.
// Everything degrades silently: no DLL, a failed bind or a failed voice = tts_available()
// is false, !say does nothing and the TTS row on CHAT EXTRAS says UNAVAILABLE.
//
// Settings (twitch_config.txt, CHAT EXTRAS rows):
//   tts=        0/1   TTS row, OFF by default
//   tts_who=    0 MODS / 1 SUBS+VIPS / 2 EVERYONE (the broadcaster always may), EVERYONE by default (Lane, 12-23)
//   tts_volume= 0..100 in steps of 10, 70 by default
//   tts_voice=  index into the installed voices, 0 by default
//   tts_names=  1 = "<name> says: <text>", 0 (default) = just the text (config file only)
//
// For other game code: tts_say(text) respects the TTS row and the volume but not TTS WHO.

#macro TTS_DLL        "zalia_tts.dll"
#macro TTS_MAX_CHARS  200
#macro TTS_USER_CD_MS 30000   // one !say per chatter per 30 s
#macro TTS_GAP_MS     8000    // and 8 s between any two

/// once, from g_Create: bind the DLL and start its worker (returns at once)
function tts_boot() {
	global.tts_dll_ok        = false; // DLL found, every function bound, tts_init said yes
	global.tts_state         = -1;    // -1 unavailable, 0 starting, 1 ready
	global.tts_applied_vol   = -1;    // what the DLL was last told (-1 = nothing yet)
	global.tts_applied_voice = -1;
	global.tts_user_last     = -1;    // ds_map chatter -> current_time of their last !say (made on first use)
	global.tts_last_ms       = -1000000;
	global.tts_last_text     = "";    // the last line handed to the voice (selftest reads it)
	global.tts_toast_ms      = -1000000;

	if (!file_exists(TTS_DLL)) { show_debug_message("TTS: " + TTS_DLL + " not found, !say off"); return false; }
	try
	{
		global.TTS_init        = external_define(TTS_DLL, "tts_init",        dll_cdecl, ty_real,   0);
		global.TTS_ready       = external_define(TTS_DLL, "tts_ready",       dll_cdecl, ty_real,   0);
		global.TTS_speak       = external_define(TTS_DLL, "tts_speak",       dll_cdecl, ty_real,   1, ty_string);
		global.TTS_stop        = external_define(TTS_DLL, "tts_stop",        dll_cdecl, ty_real,   0);
		global.TTS_set_volume  = external_define(TTS_DLL, "tts_set_volume",  dll_cdecl, ty_real,   1, ty_real);
		global.TTS_is_speaking = external_define(TTS_DLL, "tts_is_speaking", dll_cdecl, ty_real,   0);
		global.TTS_voice_count = external_define(TTS_DLL, "tts_voice_count", dll_cdecl, ty_real,   0);
		global.TTS_voice_name  = external_define(TTS_DLL, "tts_voice_name",  dll_cdecl, ty_string, 1, ty_real);
		global.TTS_set_voice   = external_define(TTS_DLL, "tts_set_voice",   dll_cdecl, ty_real,   1, ty_real);
		global.TTS_shutdown    = external_define(TTS_DLL, "tts_shutdown",    dll_cdecl, ty_real,   0);
		var _h = [global.TTS_init, global.TTS_ready, global.TTS_speak, global.TTS_stop, global.TTS_set_volume,
		          global.TTS_is_speaking, global.TTS_voice_count, global.TTS_voice_name, global.TTS_set_voice, global.TTS_shutdown];
		for (var _i = 0; _i < array_length(_h); _i++) if (_h[_i] < 0) { show_debug_message("TTS: external_define failed"); return false; }
		if (external_call(global.TTS_init) != 1) { show_debug_message("TTS: tts_init failed"); return false; }
	}
	catch (_e)
	{
		show_debug_message("TTS: could not load " + TTS_DLL + ": " + string(_e));
		return false;
	}
	global.tts_dll_ok = true;
	global.tts_state  = 0;
	show_debug_message("TTS: " + TTS_DLL + " loaded, voice starting");
	return true;
}

/// true while the voice is usable (ready, or still starting up)
function tts_available() {
	return variable_global_exists("tts_dll_ok") && global.tts_dll_ok && global.tts_state >= 0;
}

/// every frame from g_Step: notice the voice coming up, push volume / voice changes
function tts_tick() {
	if (!tts_available()) return;
	if (global.tts_state == 0)
	{
		var _r = external_call(global.TTS_ready);
		if (_r < 0) { global.tts_state = -1; show_debug_message("TTS: the Windows voice failed to start"); return; }
		if (_r == 1) { global.tts_state = 1; show_debug_message("TTS: ready, " + string(tts_voice_count()) + " voice(s)"); }
	}
	tts_apply();
}

/// tell the DLL about a changed volume (fine while starting: its queue is in order) or voice (needs ready)
function tts_apply() {
	if (!tts_available()) return;
	var _v = clamp(round(global.tts_volume), 0, 100);
	if (_v != global.tts_applied_vol && external_call(global.TTS_set_volume, _v) == 1) global.tts_applied_vol = _v;
	if (global.tts_state == 1 && global.tts_voice != global.tts_applied_voice)
	{
		var _n = tts_voice_count();
		if (_n > 0)
		{
			if (global.tts_voice < 0 || global.tts_voice >= _n) global.tts_voice = 0;
			external_call(global.TTS_set_voice, global.tts_voice);
		}
		global.tts_applied_voice = global.tts_voice;
	}
}

function tts_voice_count() {
	if (!tts_available() || global.tts_state != 1) return 0;
	return external_call(global.TTS_voice_count);
}

/// short upper-case voice name for the options row: "Microsoft David Desktop - English (United States)" -> "DAVID"
function tts_voice_label(_i) {
	if (tts_voice_count() <= 0) return "DEFAULT";
	var _s = string(external_call(global.TTS_voice_name, _i));
	var _dash = string_pos(" - ", _s); if (_dash > 0) _s = string_copy(_s, 1, _dash - 1);
	_s = string_replace(_s, "Microsoft ", "");
	_s = string_replace(_s, " Desktop", "");
	_s = string_upper(tw_trim(_s));
	var _out = "", _ok = " _/\\()*+-.,:'%&!?0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"; // the sprite font (FONT_LAYOUT)
	for (var _c = 1; _c <= string_length(_s) && string_length(_out) < 16; _c++)
	{
		var _ch = string_char_at(_s, _c);
		if (string_pos(_ch, _ok) > 0) _out += _ch;
	}
	_out = tw_trim(_out);
	return (_out == "") ? ("VOICE " + string(_i + 1)) : _out;
}

function tts_is_speaking() {
	if (!tts_available()) return false;
	return external_call(global.TTS_is_speaking) == 1;
}

function tts_stop() {
	if (!tts_available()) return false;
	return external_call(global.TTS_stop) == 1;
}

/// Game End: stop the worker (it wakes within 30 ms; the DLL waits at most 3 s)
function tts_shutdown() {
	if (!variable_global_exists("tts_dll_ok") || !global.tts_dll_ok) return;
	external_call(global.TTS_shutdown);
	global.tts_dll_ok = false;
	global.tts_state  = -1;
}

/// one URL-looking word? (scheme, www., or name.tld with a common TLD)
function tts_is_url(_w) {
	var _l = string_lower(_w);
	if (string_pos("://", _l) > 0 || string_pos("www.", _l) == 1) return true;
	var _sl = string_pos("/", _l); if (_sl > 0) _l = string_copy(_l, 1, _sl - 1);
	var _co = string_pos(":", _l); if (_co > 0) _l = string_copy(_l, 1, _co - 1);
	while (string_length(_l) > 0 && string_pos(string_char_at(_l, string_length(_l)), ".,!?;)'\"") > 0) _l = string_copy(_l, 1, string_length(_l) - 1);
	var _dot = string_last_pos(".", _l);
	if (_dot <= 1 || _dot >= string_length(_l)) return false;
	var _tld = string_copy(_l, _dot + 1, string_length(_l) - _dot);
	var _tlds = ["com","net","org","tv","gg","io","ly","be","co","me","us","uk","de","ru","info","xyz","app","dev","link","gl","to","cc","biz","site","live","stream","fm"];
	for (var _i = 0; _i < array_length(_tlds); _i++) if (_tld == _tlds[_i]) return true;
	return false;
}

/// chat text -> what the voice may read: control characters out, URLs -> "link", 200 characters
function tts_clean(_text) {
	var _s = tw_trim(string(_text));
	var _o = "";
	for (var _i = 1; _i <= string_length(_s); _i++)
	{
		var _ch = string_char_at(_s, _i), _c = ord(_ch);
		if (_c < 32 || (_c >= 127 && _c < 160)) _o += " "; // C0, DEL, C1 (a /me line is wrapped in \x01)
		else _o += _ch;
	}
	var _words = string_split(_o, " ", true);
	_o = "";
	for (var _j = 0; _j < array_length(_words); _j++)
	{
		var _w = _words[_j];
		if (tts_is_url(_w)) _w = "link";
		_o += ((_o == "") ? "" : " ") + _w;
	}
	if (string_length(_o) > TTS_MAX_CHARS) _o = string_copy(_o, 1, TTS_MAX_CHARS);
	return tw_trim(_o);
}

/// hand already-clean text to the voice
function tts_speak_raw(_text) {
	if (!tts_available() || _text == "") return false;
	tts_apply(); // a volume change reaches the queue before this line does
	if (external_call(global.TTS_speak, _text) != 1) return false;
	global.tts_last_text = _text;
	return true;
}

/// INTERNAL API for other game code (death heckles etc.): follows the TTS row and the volume, skips TTS WHO
function tts_say(_text) {
	if (!variable_global_exists("tts_on") || !global.tts_on) return false;
	return tts_speak_raw(tts_clean(_text));
}

/// chat !say, from twitch_irc_handle_line (the only layer that knows who is a mod / sub / VIP).
/// Silent when TTS is off or unavailable. Free (no points). Returns true when it was spoken.
function tts_chat_say(_sender, _arg, _is_mod, _is_subvip) {
	if (!variable_global_exists("tts_on") || !global.tts_on || !tts_available()) return false;
	var _who = variable_global_exists("tts_who") ? global.tts_who : 0;
	var _now = current_time;
	var _allowed = _is_mod || _who >= 2 || (_who == 1 && _is_subvip);
	if (!_allowed)
	{
		if (_now - global.tts_toast_ms >= 5000)
		{
			global.tts_toast_ms   = _now;
			global.tw_toast       = _sender + " -> !say is for " + ((_who == 1) ? "subs, vips and mods" : "mods");
			global.tw_toast_timer = 150;
		}
		return false;
	}
	var _text = tts_clean(_arg);
	if (_text == "") return false;

	// cooldowns: 30 s per chatter, 8 s between any two; mods skip both when MOD BYPASS is on
	var _bypass = _is_mod && (!variable_global_exists("tw_mod_bypass") || global.tw_mod_bypass);
	if (!variable_global_exists("tts_user_last") || !ds_exists(global.tts_user_last, ds_type_map)) global.tts_user_last = ds_map_create();
	var _uk = string_lower(_sender);
	if (!_bypass)
	{
		var _ul = global.tts_user_last[? _uk];
		var _wait = 0;
		if (!is_undefined(_ul) && _now - _ul < TTS_USER_CD_MS) _wait = TTS_USER_CD_MS - (_now - _ul);
		if (_now - global.tts_last_ms < TTS_GAP_MS) _wait = max(_wait, TTS_GAP_MS - (_now - global.tts_last_ms));
		if (_wait > 0)
		{
			if (_now - global.tts_toast_ms >= 2000)
			{
				global.tts_toast_ms   = _now;
				global.tw_toast       = _sender + " -> WAIT " + string(ceil(_wait / 1000)) + "S (say cooldown)";
				global.tw_toast_timer = 120;
			}
			return false;
		}
	}
	var _names = variable_global_exists("tts_names") && global.tts_names;
	if (!tts_speak_raw((_names ? (_sender + " says: ") : "") + _text)) return false;
	global.tts_last_ms = _now;
	global.tts_user_last[? _uk] = _now;
	global.tw_toast       = _sender + " -> say"; // who said it stays on screen for the streamer
	global.tw_toast_timer = 180;
	return true;
}
