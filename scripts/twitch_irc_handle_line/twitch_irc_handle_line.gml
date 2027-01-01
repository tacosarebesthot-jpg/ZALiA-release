// In-game Twitch IRC (no-bot mode). Off by default. Feeds the existing twitch_apply
// dispatcher from live chat.
//
// twitch_irc_handle_line(line) -- parse ONE raw IRC line and, if it's a chat
// "!command", route it to twitch_apply().
//
// Line shapes we handle:
//   PING :tmi.twitch.tv                              -> reply PONG (keepalive)
//   :tmi.twitch.tv 001 nick :Welcome ...             -> logged in (status=connected)
//   :nick!user@host PRIVMSG #channel :!heal please   -> a chat command
//
// A bare "!<verb> [arg]" maps DIRECTLY to a twitch_apply verb (heal/hurt/mp/drain/
// 1up/invuln/shake/dark/music/shrink/grow/slow/spell/speed/flame/spawn/swarm/flip/
// confuse/disco/freeze/smite/curse/party/refill, plus aliases). Unknown commands
// are ignored. A GLOBAL cooldown (global.tw_irc_cooldown_frames) throttles spam.

function twitch_irc_handle_line(_line) {

	if (_line == "") return;

	// ---- IRCv3 tags (CAP REQ :twitch.tv/tags): "@k=v;k=v :prefix CMD ..." ----------
	// Strip them off the front and keep the two we use: badges (broadcaster/moderator)
	// and mod=1. Everything below parses the untagged line exactly as before.
	var _is_mod = false;
	var _is_subvip = false; // 12-19 TTS WHO: subscriber / founder / vip badge (or subscriber=1 / vip=1)
	if (string_char_at(_line, 1) == "@")
	{
		var _tsp = string_pos(" ", _line);
		if (_tsp <= 0) return;
		var _tags = string_copy(_line, 2, _tsp - 2);
		_line     = string_delete(_line, 1, _tsp);
		var _tl = string_lower(_tags);
		if (string_pos("badges=", _tl) > 0)
		{
			var _b0 = string_pos("badges=", _tl) + 7;
			var _b1 = string_pos(";", string_delete(_tl, 1, _b0 - 1));
			var _badges = (_b1 > 0) ? string_copy(_tl, _b0, _b1 - 1) : string_delete(_tl, 1, _b0 - 1);
			if (string_pos("broadcaster/", _badges) > 0 || string_pos("moderator/", _badges) > 0) _is_mod = true;
			if (string_pos("subscriber/", _badges) > 0 || string_pos("founder/", _badges) > 0 || string_pos("vip/", _badges) > 0) _is_subvip = true;
		}
		if (string_pos(";mod=1", ";" + _tl) > 0) _is_mod = true;
		if (string_pos(";subscriber=1", ";" + _tl) > 0 || string_pos(";vip=1", ";" + _tl) > 0) _is_subvip = true;
	}
	if (_line == "") return;

	// ---- keepalive: Twitch PINGs, we must PONG or we get dropped -----------
	if (string_copy(_line, 1, 4) == "PING")
	{
		if (variable_global_exists("tw_irc_socket"))
			twitch_irc_send(global.tw_irc_socket, "PONG :tmi.twitch.tv");
		return;
	}

	// ---- login rejected: Twitch says so once, then closes the socket ------
	// ":tmi.twitch.tv NOTICE * :Login authentication failed" (expired / revoked token),
	// "...Login unsuccessful" or "...Improperly formatted auth". A retry cannot fix any
	// of these, so flag it: the disconnect event that follows keeps a readable status
	// and does NOT arm the reconnect loop.
	if (string_copy(_line, 1, 23) == ":tmi.twitch.tv NOTICE *")
	{
		var _notice = string_lower(_line);
		if (string_pos("authentication failed", _notice) > 0
		||  string_pos("login unsuccessful", _notice) > 0
		||  string_pos("improperly formatted auth", _notice) > 0)
		{
			global.tw_irc_auth_failed  = true;
			global.tw_irc_status       = "error: bad token";
			global.tw_irc_reconnect_at = -1;
			global.tw_toast       = "TWITCH LOGIN FAILED -- token expired? re-run setup";
			global.tw_toast_timer = 600;
			// Twitch closes its end next and no event tells us (twitch_irc_dropped): free the
			// socket now. With auth_failed set this keeps the status and arms no retry.
			twitch_irc_dropped("error: bad token");
		}
		return;
	}

	// ---- welcome (numeric 001): we are logged in --------------------------
	// flip status -> connected AND raise the shared master gate so verbs fire.
	// Anchored on the server prefix: a bare string_pos(" 001 ") also matched any CHAT
	// message containing " 001 " ("room 001 is brutal"), which faked a connect, reset
	// the reconnect counters and swallowed the message.
	if (string_copy(_line, 1, 19) == ":tmi.twitch.tv 001 ")
	{
		global.tw_irc_status = "connected";
		// arm the auto-hide timer so the "connected" status line shows only
		// transiently (~4s @60fps) and then disappears -- the user is streaming
		// and doesn't want a permanent "connected" label on screen. Decremented
		// each frame in twitch_irc_step(); the Surface_Draw_GUI_End status block
		// hides "connected" once this reaches <= 0.
		global.tw_irc_status_timer = 240;
		global.tw_enabled    = tw_chat_on_at_connect(); /* the player's own OFF stays */
		if (variable_global_exists("tw_irc_reconnect_n") && global.tw_irc_reconnect_n > 0)
		{
			global.tw_toast       = "CHAT LINK BACK";
			global.tw_toast_timer = 240;
		}
		global.tw_irc_reconnect_at = -1;
		global.tw_irc_reconnect_n  = 0;
		return;
	}

	// ---- only chat messages from here on ----------------------------------
	if (string_pos("PRIVMSG", _line) <= 0) return;

	// sender = text between the leading ':' and the '!'  (":nick!user@host ...")
	var _sender = "chat";
	if (string_char_at(_line, 1) == ":")
	{
		var _bang = string_pos("!", _line);
		if (_bang > 2) _sender = string_copy(_line, 2, _bang - 2);
	}

	// message = everything after the SECOND ':'  (":prefix PRIVMSG #chan :msg")
	var _msg = "";
	var _first = string_pos(":", _line); // leading ':' (position 1 for a normal line)
	if (_first > 0)
	{
		var _rest   = string_copy(_line, _first + 1, string_length(_line) - _first);
		var _second = string_pos(":", _rest);
		if (_second > 0)
			_msg = string_copy(_rest, _second + 1, string_length(_rest) - _second);
	}

	_msg = tw_trim(_msg); // strip a trailing CR and any padding

	// the channel owner is a mod whether or not the badge tag arrived
	if (variable_global_exists("tw_irc_channel") && string_lower(_sender) == string_lower(string(global.tw_irc_channel))) _is_mod = true;

	// IGNORE LIST (!ignore <name>, mods only): a muted chatter is invisible to the whole
	// system -- no commands, no votes, no points, not even the joke pools.
	if (tw_ignore_has(_sender))
	{
		// 12-19 (12-18 VOD 1:11, a mod ignored himself and was stuck): whoever ignored THEMSELVES may type
		// !unignore (bare, or with their own name) to come back. Ignored by someone else: still silent.
		var _um = string_lower(_msg);
		if (tw_ignore_is_self(_sender) && (string_pos("!unignore", _um) == 1 || string_pos("!unmute", _um) == 1 || string_pos("!z2unignore", _um) == 1))
		{
			var _ua = "", _usp = string_pos(" ", _um);
			if (_usp > 0) _ua = tw_trim(string_replace(string_delete(_um, 1, _usp), "@", ""));
			if (_ua == "" || _ua == string_lower(_sender))
			{
				tw_ignore_remove(_sender);
				global.tw_toast       = _sender + " -> un-ignored themselves. welcome back.";
				global.tw_toast_timer = 240;
			}
		}
		return;
	}

	tw_chatter_note(_sender); // CHAT JOKES: {chatter} pool -- every talker, command or not
	tw_points_earn(_sender);  // POINTS: 1 per message (twitch_points)
	if (_msg == "") return;
	tw_mood_words(_sender, _msg); // CHAT MOOD (12-25)

	// A running !vote reads plain chat: "dark", "!dark", "1", "2" all count. Consumed here
	// so "!dark" typed as a vote is a vote, not a command.
	if (tw_vote_active() && tw_vote_cast(_sender, _msg)) return;

	if (string_char_at(_msg, 1) != "!") return;

	// split "!verb arg..." into verb + (everything after the first space) arg.
	var _verb = _msg;
	var _arg  = "";
	var _sp   = string_pos(" ", _msg);
	if (_sp > 0)
	{
		_verb = string_copy(_msg, 1, _sp - 1);
		_arg  = tw_trim(string_copy(_msg, _sp + 1, string_length(_msg) - _sp));
	}

	// drop the leading '!' and lowercase -> bare verb ("!heal" -> "heal")
	// normalize the verb BEFORE the known-verb gate: clean stray unicode/punctuation
	// (chatters paste U+034F after commands -- "!slow ͏" -- which silently killed
	// the verb on four streams), and split a trailing number into the argument so
	// "!hurt4" works like "!hurt 4". Both dead-command shapes are heavily documented
	// in the VOD rips (CHAT_IDEAS_2026-09-10.md).
	_verb = tw_clean_command(string_delete(string(_verb), 1, 1)); // strip "!", then clean
	if (_verb == "") return;
	// 11-20 VOD (owner): StreamElements on Lane's channel answers !bet / !points / !top / !commands
	// before the game can, so every verb also works with a z2 prefix: !z2bet !z2points !z2top, and
	// !z2<anything> for the rest. The prefix comes off here, before the typo hint and the dispatcher.
	if (string_length(_verb) > 2 && string_copy(_verb, 1, 2) == "z2" && tw_irc_is_verb(string_delete(_verb, 1, 2)))
		_verb = string_delete(_verb, 1, 2);

	// ---- !bug <text>: HOME BUILD only (home_report). Any viewer, one a minute each. In a
	// public copy (no home_config.txt key) it is swallowed silently: no toast, no file.
	if (_verb == "bug")
	{
		var _bt = home_bug_command(_sender, _arg);
		if (_bt != "") { global.tw_toast = _bt; global.tw_toast_timer = 240; }
		return;
	}

	// ---- 12-19 TEXT TO SPEECH (scripts/tts): !say <text> and the mods' !shutup / !ttsstop.
	// Here, not in twitch_apply: only this layer knows mod / sub / VIP, and the text keeps its case.
	// Free, own cooldowns (30 s per chatter, 8 s between any two), never arms the command cooldowns.
	if (_verb == "say" || _verb == "z2say")
	{
		var _said = tts_chat_say(_sender, _arg, _is_mod, _is_subvip);
		if (_said) home_cmd_log(_sender, "say", _arg, true); /* HOME BUILD: who said what, for bug reports */
		return;
	}
	if (_verb == "shutup" || _verb == "ttsstop" || _verb == "z2shutup")
	{
		if (!_is_mod)
		{
			global.tw_toast       = _sender + " -> !" + _verb + " is mods only";
			global.tw_toast_timer = 180;
		}
		else if (tts_available())
		{
			tts_stop();
			global.tw_toast       = _sender + " -> " + tw_pick_main(["tts stopped", "tts stopped. finally."]);
			global.tw_toast_timer = 120;
		}
		return;
	}

	// ---- MOD VERBS: handled here because only this layer knows who is a mod --------
	// !ignore <name> / !unignore <name> (aliases !mute / !unmute). Never cost points, never
	// touch the cooldowns, never reach the dispatcher.
	if (_verb == "ignore" || _verb == "mute" || _verb == "unignore" || _verb == "unmute")
	{
		var _target = string_lower(tw_trim(string_replace(string(_arg), "@", "")));
		var _sp2 = string_pos(" ", _target); if (_sp2 > 0) _target = string_copy(_target, 1, _sp2 - 1);
		if (!_is_mod)
		{
			global.tw_toast       = _sender + " -> !" + _verb + " is mods only";
			global.tw_toast_timer = 180;
		}
		else if (_target == "")
		{
			global.tw_toast       = "!" + _verb + " name   (" + string(tw_ignore_count()) + " ignored)"; // no < > in the sprite font
			global.tw_toast_timer = 240;
		}
		else if (variable_global_exists("tw_irc_channel") && _target == string_lower(string(global.tw_irc_channel)))
		{
			global.tw_toast       = _sender + " -> " + tw_pick_main(["nice try. the streamer stays.", "nice try. he lives here."]);
			global.tw_toast_timer = 240;
		}
		else if (_verb == "ignore" || _verb == "mute")
		{
			var _selfig = (_target == string_lower(_sender));
			tw_ignore_add(_target, _selfig);
			global.tw_toast       = _selfig ? (_sender + " -> ignored themselves. !unignore to undo") : (_sender + " -> " + _target + " IGNORED. !unignore");
			global.tw_toast_timer = 300;
		}
		else
		{
			var _was = tw_ignore_remove(_target);
			global.tw_toast       = _sender + " -> " + _target + (_was ? " can play again" : " was not ignored");
			global.tw_toast_timer = 240;
		}
		return;
	}

	if (!tw_irc_is_verb(_verb))
	{
		// "!hurt4" / "!freeze30": letter-prefix is a known verb -> move the digits
		// into the argument. (Skip "1up"-style verbs: they never reach this branch.)
		var _letters = string_letters(_verb);
		var _digits  = string_digits(_verb);
		if (_letters != "" && _digits != "" && tw_irc_is_verb(_letters))
		{
			_verb = _letters;
			if (string(_arg) == "") _arg = _digits;
		}
		else
		{
			// Typo hint (v2.1.7): a NEAR miss gets one "did you mean" plate, so chat can
			// see why nothing happened (stasus / resuffle / refil / smimte / ivuln all
			// happened live). The dispatcher's own "unknown:" toast is unreachable over
			// IRC because this gate returns first. Throttled to one per 2 s so joke-spam
			// (!papi !cheese) can't flood the plates; far-from-anything stays silent.
			if (!variable_global_exists("tw_fz_toast_frame")) global.tw_fz_toast_frame = -1000;
			if (variable_global_exists("tw_irc_frame")
			&&  global.tw_irc_frame - global.tw_fz_toast_frame >= 120)
			{
				var _sugg = tw_fuzzy_verb(_verb);
				if (_sugg != "")
				{
					global.tw_fz_toast_frame = global.tw_irc_frame;
					global.tw_toast       = _sender + " -> !" + _verb + tw_pick_main(["? did you mean !", "? close. !"]) + _sugg;
					global.tw_toast_timer = 240;
				}
			}
			return;
		}
	}

	// POINTS ECONOMY: can the viewer pay? Checked before the cooldown, so a broke viewer
	// neither arms the cooldown for everyone nor pays; the deduction happens after the
	// dispatcher reports the command took effect.
	var _bill_verb = tw_alias_verb(_verb);
	if (!tw_points_afford(_sender, _bill_verb)) return;

	// ---- cooldowns (spam guard) ----------------------------------------------
	// Mods and the broadcaster skip both when MOD BYPASS is on (mod_bypass= in the config,
	// default on) -- and a bypassed command does not arm the global timer for everyone else.
	var _bypass = _is_mod && (!variable_global_exists("tw_mod_bypass") || global.tw_mod_bypass);

	// PER-USER cooldown (user_cooldown= frames, default 30 s): one chatter cannot chain
	// !root / !stasis every global tick and hold Link still forever (review 09-30).
	if (!_bypass && variable_global_exists("tw_irc_frame")
	&&  variable_global_exists("tw_user_cooldown_frames") && global.tw_user_cooldown_frames > 0)
	{
		if (!variable_global_exists("tw_irc_user_last") || !ds_exists(global.tw_irc_user_last, ds_type_map))
			global.tw_irc_user_last = ds_map_create();
		var _uk   = string_lower(_sender);
		var _ul   = global.tw_irc_user_last[? _uk];
		if (!is_undefined(_ul) && global.tw_irc_frame - _ul < global.tw_user_cooldown_frames)
		{
			if (!variable_global_exists("tw_ucd_toast_frame")) global.tw_ucd_toast_frame = -1000;
			if (global.tw_irc_frame - global.tw_ucd_toast_frame >= 120)
			{
				global.tw_ucd_toast_frame = global.tw_irc_frame;
				var _ucd_left = ceil((global.tw_user_cooldown_frames - (global.tw_irc_frame - _ul)) / 60);
				global.tw_toast       = _sender + " -> WAIT " + string(_ucd_left) + tw_pick_main(["S (your cooldown)", "S. you again?"]);
				global.tw_toast_timer = 120;
			}
			return;
		}
	}

	// GLOBAL cooldown: one throttle for everyone: ignore any accepted command within
	// global.tw_irc_cooldown_frames of the previous accepted one.
	if (!_bypass
	&&  variable_global_exists("tw_irc_cooldown_frames")
	&&  variable_global_exists("tw_irc_last_cmd")
	&&  variable_global_exists("tw_irc_frame"))
	{
		if (global.tw_irc_frame - global.tw_irc_last_cmd < global.tw_irc_cooldown_frames)
		{
			// say how long, at most once every 2 s so spam can't flood the plates
			if (!variable_global_exists("tw_cd_toast_frame")) global.tw_cd_toast_frame = -1000;
			if (global.tw_irc_frame - global.tw_cd_toast_frame >= 120)
			{
				global.tw_cd_toast_frame = global.tw_irc_frame;
				var _cd_left = ceil((global.tw_irc_cooldown_frames - (global.tw_irc_frame - global.tw_irc_last_cmd)) / 60);
				global.tw_toast       = _sender + " -> WAIT " + string(_cd_left) + tw_pick_main(["S (cooldown)", "S. patience, chat."]);
				global.tw_toast_timer = 120;
			}
			return;
		}
		global.tw_irc_last_cmd = global.tw_irc_frame;
	}
	if (!_bypass && variable_global_exists("tw_irc_user_last") && ds_exists(global.tw_irc_user_last, ds_type_map)
	&&  variable_global_exists("tw_irc_frame"))
	{   global.tw_irc_user_last[? string_lower(_sender)] = global.tw_irc_frame;  }

	// hand off to the EXISTING dispatcher (itself gated on global.tw_enabled).
	// Duration: pass EMPTY, not a number -- the hardcoded 300 here pinned EVERY
	// chat effect to 5s and silently defeated the owner's EFFECT LENGTH setting
	// (the options-menu value never reached IRC effects at all). Empty ->
	// twitch_apply falls back to global.tw_effect_secs, same as the drop-file path.
	var _pts_on  = variable_global_exists("tw_points_on") && global.tw_points_on;
	var _bal0    = _pts_on ? tw_points_get(_sender) : 0;
	var _queue0  = (variable_global_exists("tw_swarm_queue") && is_array(global.tw_swarm_queue)) ? array_length(global.tw_swarm_queue) : 0;

	twitch_apply(_verb, _arg, _sender, "");
	var _fired = variable_global_exists("tw_apply_ok") && global.tw_apply_ok;
	if (_fired) tw_points_deduct(_sender, _bill_verb);
	home_cmd_log(_sender, _verb, _arg, _fired); // HOME BUILD: recent commands for bug reports

	// A queued !swarm is paid for now and delivered later. Note what was really paid on the
	// queue entry itself, so tw_effects_clear_all can hand it back if a death or a file load
	// empties the queue before it lands.
	var _paid = _pts_on ? (_bal0 - tw_points_get(_sender)) : 0;
	if (_paid > 0 && variable_global_exists("tw_swarm_queue") && is_array(global.tw_swarm_queue) && array_length(global.tw_swarm_queue) > _queue0)
	{
		var _qe = global.tw_swarm_queue[array_length(global.tw_swarm_queue) - 1];
		_qe.paid = _paid;  _qe.payer = _sender;
	}
	// same for a !flute waiting for the overworld
	if (variable_global_exists("tw_flute_pending") && is_struct(global.tw_flute_pending) && global.tw_flute_pending.fresh)
	{
		global.tw_flute_pending.fresh = false;
		global.tw_flute_pending.paid  = max(0, _paid);
		global.tw_flute_pending.payer = _sender;
	}
}
