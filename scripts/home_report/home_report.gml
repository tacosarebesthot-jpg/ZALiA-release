// HOME BUILD + AUTOMATIC BUG REPORTS (2026-12-19)
//
// The streamer never sends bug reports, so HIS copy of the game sends them by itself.
// What makes a copy "his" is a key file nobody else has:
//
//   %LOCALAPPDATA%\ZALiA\home_config.txt      (working_directory, beside twitch_config.txt)
//       report_webhook=<Discord webhook URL>
//
// No key file (every public player) -> global.home_build = false: no report files are
// written and NOTHING is ever sent. No URL lives in the repo; it only exists in that file.
//
// Flow: a trigger (crash handler in g_Create, or a viewer's !bug in twitch_irc_handle_line)
// calls home_report_write() -> one text file in working_directory + "reports/".
// home_report_tick() (g_Step, every frame, cheap) posts the oldest pending file as
// {"content": "..."} with http_request; home_report_http() (g's Async HTTP event,
// objects/g/Other_62) deletes the file only on a 2xx. A failed file is skipped for the
// rest of the session and retried next boot. The folder is capped at the newest 20.

#macro HOME_REPORT_MAX      20     // files kept in reports/ (newest win)
#macro HOME_REPORT_GAP_MS   5000   // at most one send every 5 s
#macro HOME_REPORT_TRIM     1900   // Discord's limit is 2000; leave room
#macro HOME_BUG_COOLDOWN_MS 60000  // one !bug per viewer per minute
#macro HOME_CMD_RING        10     // recent chat commands carried in a report


/// home_config_read(path) -- the report_webhook value from a key file, "" if absent/empty.
/// Same key=value / # comment rules as zweb_twitch_cfg_read (obj_zalia_web).
function home_config_read(_path) {
	if (!file_exists(_path)) return "";
	var _f = file_text_open_read(_path);
	if (_f == -1) return "";
	var _url = "";
	while (!file_text_eof(_f))
	{
		var _line = string_trim(file_text_read_string(_f));
		file_text_readln(_f);
		if (_line == "" || string_char_at(_line, 1) == "#") continue;
		var _eq = string_pos("=", _line);
		if (_eq <= 1) continue;
		if (string_lower(string_trim(string_copy(_line, 1, _eq - 1))) == "report_webhook")
			_url = string_trim(string_copy(_line, _eq + 1, string_length(_line) - _eq));
	}
	file_text_close(_f);
	return _url;
}


/// home_build_init() -- once from g_Create. Reads the key file and resets the sender state.
function home_build_init() {
	global.home_report_url  = home_config_read(working_directory + "home_config.txt");
	global.home_build       = (global.home_report_url != "");
	global.home_cmd_ring    = [];       // last HOME_CMD_RING chat commands, oldest first
	global.home_send_id     = -1;       // http_request id in flight (-1 = none)
	global.home_send_file   = "";       // the file that request carries
	global.home_send_next   = 0;        // current_time before which nothing is sent
	global.home_send_skip   = [];       // files that failed this session (retried next boot)
	global.home_send_fails  = 0;        // 3 failures -> stop for this session
	global.home_bug_last    = ds_map_create(); // lowercased viewer -> current_time of their last !bug
	global.home_last_report = "";       // path of the newest report this session wrote
	if (DEV) show_debug_message("[HOME] home_build=" + string(global.home_build));
}


/// home_cmd_log(sender, verb, arg, ok) -- ring buffer of chat commands that reached the dispatcher.
function home_cmd_log(_who, _verb, _arg, _ok) {
	if (!variable_global_exists("home_cmd_ring")) return;
	var _s = home_hms() + " " + string(_who) + " !" + string(_verb)
	       + ((string(_arg) != "") ? " " + string(_arg) : "") + (_ok ? "" : " (refused)");
	array_push(global.home_cmd_ring, _s);
	while (array_length(global.home_cmd_ring) > HOME_CMD_RING) array_delete(global.home_cmd_ring, 0, 1);
}


/// two-digit zero pad
function home_pad2(_n) { return (_n < 10 ? "0" : "") + string(_n); }

/// "HH:MM:SS" local time
function home_hms() {
	var _d = date_current_datetime();
	return home_pad2(date_get_hour(_d)) + ":" + home_pad2(date_get_minute(_d)) + ":" + home_pad2(date_get_second(_d));
}


/// home_report_dir() -- the queue folder (with trailing slash)
function home_report_dir() { return working_directory + "reports/"; }


/// home_report_list() -- pending report file NAMES, oldest first (names sort by time).
function home_report_list() {
	var _out = [];
	var _dir = home_report_dir();
	if (!directory_exists(_dir)) return _out;
	var _n = file_find_first(_dir + "report_*.txt", 0);
	while (_n != "")
	{
		array_push(_out, _n);
		_n = file_find_next();
	}
	file_find_close();
	array_sort(_out, true);
	return _out;
}

function home_report_count() { return array_length(home_report_list()); }


/// home_report_text(kind, who, body) -- the report body: version, time, room, stats, recent commands, body.
function home_report_text(_kind, _who, _body) {
	var _s = "**ZALiA " + ZALIA_VERSION + " " + string(_kind) + "**";
	if (string(_who) != "") _s += " from " + string(_who);
	_s += "\ntime: " + date_datetime_string(date_current_datetime());
	var _rm = room_get_name(room);
	try { if (instance_exists(g)) _rm = string(g.rm_name) + " (" + _rm + ")"; } catch (_e1) { }
	_s += "\nroom: " + _rm;
	try { if (instance_exists(f)) _s += "\nhp: " + string(f.hp) + "  mp: " + string(f.mp); } catch (_e2) { }
	if (variable_global_exists("pc_lives")) _s += "  lives: " + string(global.pc_lives);
	_s += "\nlast chat commands:";
	if (!variable_global_exists("home_cmd_ring") || array_length(global.home_cmd_ring) == 0) _s += " (none)";
	else for (var _i = 0; _i < array_length(global.home_cmd_ring); _i++) _s += "\n  " + global.home_cmd_ring[_i];
	_s += "\n---\n" + string(_body);
	return _s;
}


/// home_report_write(kind, who, body) -- queue one report. Home build only; returns the path or "".
/// Safe to call from the crash handler (never throws, never sends).
function home_report_write(_kind, _who, _body) {
	if (!variable_global_exists("home_build") || !global.home_build) return "";
	var _path = "";
	try
	{
		var _dir = home_report_dir();
		if (!directory_exists(_dir)) directory_create(_dir);
		var _d = date_current_datetime();
		var _stamp = string(date_get_year(_d)) + home_pad2(date_get_month(_d)) + home_pad2(date_get_day(_d))
		           + "_" + home_pad2(date_get_hour(_d)) + home_pad2(date_get_minute(_d)) + home_pad2(date_get_second(_d));
		var _k = 0;
		do { _path = _dir + "report_" + _stamp + "_" + home_pad2(_k) + ".txt"; _k++; } until (!file_exists(_path) || _k > 99);
		var _fh = file_text_open_write(_path);
		if (_fh == -1) return "";
		file_text_write_string(_fh, home_report_text(_kind, _who, _body));
		file_text_close(_fh);
		global.home_last_report = _path;

		/* cap: newest HOME_REPORT_MAX survive */
		var _all = home_report_list();
		for (var _i = 0; _i < array_length(_all) - HOME_REPORT_MAX; _i++)
			if (_dir + _all[_i] != global.home_send_file) file_delete(_dir + _all[_i]);
	}
	catch (_e) { return ""; }
	return _path;
}


/// home_bug_command(sender, text) -> toast text ("" = say nothing). Called by
/// twitch_irc_handle_line for "!bug"; public builds return "" and do nothing.
function home_bug_command(_who, _text) {
	if (!variable_global_exists("home_build") || !global.home_build) return "";
	var _k = string_lower(string(_who));
	var _last = global.home_bug_last[? _k];
	if (!is_undefined(_last) && current_time - _last < HOME_BUG_COOLDOWN_MS)
		return _who + " -> !bug again in " + string(ceil((HOME_BUG_COOLDOWN_MS - (current_time - _last)) / 1000)) + "s";
	_text = string_trim(string(_text));
	if (_text == "") return _who + " -> !bug what happened? (type it after !bug)";
	if (string_length(_text) > 400) _text = string_copy(_text, 1, 400);
	if (home_report_write("chat !bug", _who, _text) == "") return "";
	global.home_bug_last[? _k] = current_time;
	return _who + tw_pick_main([" -> bug noted. thanks!", " -> bug noted. now a feature."]);
}


/// home_report_tick() -- every frame from g_Step. Posts the oldest pending report.
function home_report_tick() {
	if (!variable_global_exists("home_build") || !global.home_build) return;
	if (global.home_report_url == "" || global.home_send_id != -1) return;
	if (global.home_send_fails >= 3 || current_time < global.home_send_next) return;
	global.home_send_next = current_time + HOME_REPORT_GAP_MS; // also paces the folder scan

	var _all = home_report_list();
	var _pick = "";
	for (var _i = 0; _i < array_length(_all); _i++)
	{
		var _skip = false;
		for (var _j = 0; _j < array_length(global.home_send_skip); _j++) if (global.home_send_skip[_j] == _all[_i]) { _skip = true; break; }
		if (!_skip) { _pick = _all[_i]; break; }
	}
	if (_pick == "") return;

	var _path = home_report_dir() + _pick;
	var _txt = "";
	var _b = buffer_load(_path);
	if (_b >= 0) { _txt = buffer_read(_b, buffer_text); buffer_delete(_b); }
	if (string_trim(_txt) == "") { file_delete(_path); return; } // Discord refuses empty content
	if (string_length(_txt) > HOME_REPORT_TRIM) _txt = string_copy(_txt, 1, HOME_REPORT_TRIM - 3) + "...";

	/* allowed_mentions: a viewer typing @everyone in !bug must not ping the server */
	var _body = json_stringify({ content: _txt, allowed_mentions: { parse: [] } });
	var _hdr = ds_map_create();
	_hdr[? "Content-Type"] = "application/json";
	global.home_send_id   = http_request(global.home_report_url, "POST", _hdr, _body);
	global.home_send_file = _pick;
	ds_map_destroy(_hdr);
	if (global.home_send_id < 0) { global.home_send_id = -1; global.home_send_file = ""; global.home_send_fails++; }
}


/// home_report_http() -- from g's Async HTTP event (async_load is the HTTP map).
function home_report_http() {
	if (!variable_global_exists("home_send_id") || global.home_send_id == -1) return;
	if (async_load[? "id"] != global.home_send_id) return;
	var _st = async_load[? "status"];
	if (_st == 1) return; // still downloading
	var _code = async_load[? "http_status"];
	if (is_undefined(_code)) _code = 0;
	if (_st == 0 && _code >= 200 && _code < 300)
	{
		file_delete(home_report_dir() + global.home_send_file);
		if (DEV) show_debug_message("[HOME] sent " + global.home_send_file + " (" + string(_code) + ")");
	}
	else
	{
		array_push(global.home_send_skip, global.home_send_file);
		global.home_send_fails++;
		if (DEV) show_debug_message("[HOME] send failed " + global.home_send_file + " status=" + string(_st) + " http=" + string(_code));
	}
	global.home_send_id   = -1;
	global.home_send_file = "";
}
