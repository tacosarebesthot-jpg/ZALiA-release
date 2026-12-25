/// @description  twitch_config_save()
// ============================================================================
// Persist the two values the TWITCH options menu can change -- cooldown and
// effect length -- back into %LOCALAPPDATA%\ZALiA\twitch_config.txt.
//
// The critical property here is that this is a REWRITE, NOT A TRUNCATE-AND-WRITE.
// That file holds the owner's oauth token. Rewriting the whole file from the
// globals we happen to know about would silently destroy the token and the
// channel name, and the failure would only show up next time they tried to
// connect. So: read every existing line, replace only the keys we own, keep
// everything else verbatim (including comments and any key added later), and
// append our keys only if they were absent.
//
// Format is `key=value`, one per line, matching twitch_irc_load_config.
// Keys owned here: `cooldown` (FRAMES, as the loader expects) and
// `effect_secs`.
//
// If the file does not exist we create it with just our two keys -- we never
// invent a token.
// ============================================================================
function twitch_config_save() {

    var _path = working_directory + "twitch_config.txt";

    if (!variable_global_exists("tw_irc_cooldown_frames")) global.tw_irc_cooldown_frames = 600;
    if (!variable_global_exists("tw_effect_secs"))         global.tw_effect_secs         = 5;

    // ---- read the existing file verbatim -----------------------------------
    var _lines = [];
    if (file_exists(_path))
    {
        var _fr = file_text_open_read(_path);
        if (_fr != -1)
        {
            while (!file_text_eof(_fr))
            {
                array_push(_lines, file_text_read_string(_fr));
                file_text_readln(_fr);
            }
            file_text_close(_fr);
        }
    }

    // ---- replace our keys in place -----------------------------------------
    var _wrote_cd  = false;
    var _wrote_dur = false;
    var _wrote_ac  = false;
    var _wrote_jk  = false;
    var _ac_val    = (variable_global_exists("tw_irc_autoconnect") && global.tw_irc_autoconnect) ? "1" : "0";
    var _jk_val    = variable_global_exists("tw_jokes_mode") ? string(global.tw_jokes_mode) : "1";
    var _wrote_as  = false;
    var _as_val    = (!variable_global_exists("tw_autosave") || global.tw_autosave) ? "1" : "0";
    var _wrote_pt  = false;
    var _pt_val    = (variable_global_exists("tw_points_on") && global.tw_points_on) ? "1" : "0";
    var _wrote_rl  = false;
    var _rl_val    = (!variable_global_exists("tw_rl") || global.tw_rl) ? "1" : "0"; // defaults ON, like autosave

    // v2.1.4 player options (TWITCH OPTIONS page): owned keys handled generically --
    // [key, value]. toast_* = seconds a toast type stays up (0 = off); the rest 1/0.
    var _own = [
        ["toast_music", string(tw_toast_secs_get("music"))],
        ["toast_chat",  string(tw_toast_secs_get("chat"))],
        ["toast_game",  string(tw_toast_secs_get("game"))],
        ["splash",      (!variable_global_exists("tw_splash_enabled") || global.tw_splash_enabled) ? "1" : "0"],
        ["loz_jingle",  (!variable_global_exists("tw_loz_jingle")     || global.tw_loz_jingle)     ? "1" : "0"],
        ["bigtimer",    (!variable_global_exists("QuestTimer_scale")  || global.QuestTimer_scale > 1) ? "1" : "0"],
        // 09-30 review: per-user cooldown (frames), mod cooldown bypass, effect timers HUD
        ["user_cooldown", string(variable_global_exists("tw_user_cooldown_frames") ? global.tw_user_cooldown_frames : 1800)],
        ["mod_bypass",    (!variable_global_exists("tw_mod_bypass")  || global.tw_mod_bypass)  ? "1" : "0"],
        ["effects_hud",   (!variable_global_exists("tw_effects_hud") || global.tw_effects_hud) ? "1" : "0"],
        // 10-09 VOD round: the command blip (COMMAND SOUND row). cmd_sound_name= stays file-only.
        ["cmd_sound",     (!variable_global_exists("tw_cmd_sound")   || global.tw_cmd_sound)   ? "1" : "0"],
        // 10-14: the CHAT EXTRAS page owns these, so the menu and the file never disagree.
        ["first_use_hint", (variable_global_exists("tw_first_use_hint") && global.tw_first_use_hint) ? "1" : "0"],
        ["oneup_nudge",    string(variable_global_exists("tw_oneup_nudge_min") ? global.tw_oneup_nudge_min : 0)],
        ["swarm_cap",      string(variable_global_exists("tw_swarm_cap")      ? global.tw_swarm_cap      : 14)],
        ["toasty_1in",     string(variable_global_exists("tw_toasty_1in")     ? global.tw_toasty_1in     : 10)], // 11-08: was toasty= percent
        ["announcer",      (!variable_global_exists("tw_announcer") || global.tw_announcer) ? "1" : "0"],
        ["babality",       string(variable_global_exists("tw_babality_pct")   ? global.tw_babality_pct   : 15)],
        ["bets",           (!variable_global_exists("tw_bets_on")   || global.tw_bets_on)   ? "1" : "0"],
        ["bounty",         (variable_global_exists("tw_bounty_on") && global.tw_bounty_on)   ? "1" : "0"],
        // 10-24: HELP CARD (off by default) and COMMAND PRICES (on by default)
        ["help_card",      (variable_global_exists("tw_help_card")  && global.tw_help_card)   ? "1" : "0"],
        ["cmd_prices",     (!variable_global_exists("tw_cmd_prices") || global.tw_cmd_prices) ? "1" : "0"],
        // Lane 10-28: INFINITE LIVES (off by default)
        ["inf_lives",      (variable_global_exists("tw_inf_lives")  && global.tw_inf_lives)   ? "1" : "0"],
        // Lane 11-06: NO MERCY (!challenge allowed, on by default)
        ["challenge",      (!variable_global_exists("tw_challenge_on") || global.tw_challenge_on) ? "1" : "0"],
        // 11-08: FAST MUSIC (music speeds up during !speed / !meth, on by default)
        ["fast_music",     (!variable_global_exists("tw_fast_music") || global.tw_fast_music) ? "1" : "0"],
        // 12-09 MK round: KAHN HECKLES / VS SCREEN / DEATH JOKES rows, all on by default
        ["kahn",           (!variable_global_exists("tw_kahn")        || global.tw_kahn)        ? "1" : "0"],
        ["vs_screen",      (!variable_global_exists("tw_vs_screen")   || global.tw_vs_screen)   ? "1" : "0"],
        ["death_jokes",    (!variable_global_exists("tw_death_jokes") || global.tw_death_jokes) ? "1" : "0"],
        ["cameo",          (!variable_global_exists("tw_cameo")       || global.tw_cameo)       ? "1" : "0"],
        // 12-16: the Met half of CAMEO MOBS, on by default once the owner had seen it (no menu row, config only)
        ["cameo_met",      (!variable_global_exists("tw_cameo_met")   || global.tw_cameo_met)   ? "1" : "0"],
        // 12-16 XMAS MODE row (the calendar override xmas_force= and present_coal_1in= are read-only keys)
        ["xmas",           (!variable_global_exists("tw_xmas_on")     || global.tw_xmas_on)     ? "1" : "0"],
        ["xmas_music",     (variable_global_exists("tw_xmas_music") && global.tw_xmas_music) ? "1" : "0"],
        ["graveyard",      global.go_yard ? "1" : "0"], // 12-24 GRAVEYARD, GRAVES RISE rows
        ["graves_rise",    global.go_yard_rise ? "1" : "0"],
        ["room_graves",    global.tw_graves ? "1" : "0"], // 12-25 rows
        ["nemesis",        global.tw_nemesis_on ? "1" : "0"],
        ["run_card",       global.tw_run_card ? "1" : "0"],
        ["chat_mood",      string(global.tw_mood_mode)],
        ["popups",         string(global.tw_toast_max)],
        ["help_only",      (variable_global_exists("tw_help_only") && global.tw_help_only) ? "1" : "0"], // 12-24 HELPERS ONLY row
        ["santa_sleigh",   (!variable_global_exists("tw_sleigh_on")   || global.tw_sleigh_on)   ? "1" : "0"],
        // 12-18 NAVI VOICE row
        ["navi_voice",     (!variable_global_exists("tw_navi_voice")  || global.tw_navi_voice)  ? "1" : "0"],
        // 12-19 TEXT TO SPEECH rows (tts_names= has no row, config file only)
        ["tts",            (variable_global_exists("tts_on")    && global.tts_on)    ? "1" : "0"],
        ["tts_who",        string(variable_global_exists("tts_who")    ? global.tts_who    : 0)],
        ["tts_volume",     string(variable_global_exists("tts_volume") ? global.tts_volume : 70)],
        ["tts_voice",      string(variable_global_exists("tts_voice")  ? global.tts_voice  : 0)],
        ["tts_names",      (variable_global_exists("tts_names") && global.tts_names) ? "1" : "0"]
    ];
    var _own_wrote = array_create(array_length(_own), false);

    for (var _i = 0; _i < array_length(_lines); _i++)
    {
        var _line = _lines[_i];
        if (!is_string(_line)) continue;

        // compare on the trimmed, lowercased key only -- leave the rest untouched
        var _eq = string_pos("=", _line);
        if (_eq <= 1) continue;

        // tw_trim, not string_trim: the loader deliberately hand-rolls this so config
        // parsing survives Windows CRLF and padding around "key = value". Use the same
        // helper so save and load agree on what a key looks like.
        var _key = string_lower(tw_trim(string_copy(_line, 1, _eq - 1)));

        if (_key == "cooldown")
        {
            _lines[_i] = "cooldown=" + string(global.tw_irc_cooldown_frames);
            _wrote_cd  = true;
        }
        else if (_key == "effect_secs")
        {
            _lines[_i] = "effect_secs=" + string(global.tw_effect_secs);
            _wrote_dur = true;
        }
        else if (_key == "autoconnect")
        {
            _lines[_i] = "autoconnect=" + _ac_val;
            _wrote_ac  = true;
        }
        else if (_key == "jokes")
        {
            _lines[_i] = "jokes=" + _jk_val;
            _wrote_jk  = true;
        }
        else if (_key == "autosave")
        {
            _lines[_i] = "autosave=" + _as_val;
            _wrote_as  = true;
        }
        else if (_key == "points")
        {
            _lines[_i] = "points=" + _pt_val;
            _wrote_pt  = true;
        }
        else if (_key == "rl")
        {
            _lines[_i] = "rl=" + _rl_val;
            _wrote_rl  = true;
        }
        else
        {
            for (var _o = 0; _o < array_length(_own); _o++)
            {
                if (_key == _own[_o][0])
                {
                    _lines[_i]     = _own[_o][0] + "=" + _own[_o][1];
                    _own_wrote[_o] = true;
                }
            }
        }
    }
    for (var _o2 = 0; _o2 < array_length(_own); _o2++)
    {
        if (!_own_wrote[_o2]) array_push(_lines, _own[_o2][0] + "=" + _own[_o2][1]);
    }

    if (!_wrote_cd)  array_push(_lines, "cooldown="    + string(global.tw_irc_cooldown_frames));
    if (!_wrote_dur) array_push(_lines, "effect_secs=" + string(global.tw_effect_secs));
    if (!_wrote_ac)  array_push(_lines, "autoconnect=" + _ac_val); // 1 = join chat on boot (twitch_irc_step)
    if (!_wrote_jk)  array_push(_lines, "jokes=" + _jk_val);       // 0 NORMAL text, 1 CLEAN jokes, 2 DIRTY (twitch_jokes)
    if (!_wrote_as)  array_push(_lines, "autosave=" + _as_val);    // 1 = rolling checkpoints (tw_checkpoint_tick)
    if (!_wrote_pt)  array_push(_lines, "points=" + _pt_val);      // 1 = chat points economy (twitch_points)
    if (!_wrote_rl)  array_push(_lines, "rl=" + _rl_val);          // 1 = ROCKET LEAGUE quick-chat plates + verbs (round 11)

    // ---- write it back ------------------------------------------------------
    // Atomic: the old open_write truncated FIRST, so a crash mid-write lost the token this
    // whole function is careful to preserve.
    var _text = "";
    for (var _j = 0; _j < array_length(_lines); _j++) _text += string(_lines[_j]) + "\r\n";
    if (!file_text_write_atomic(_path, _text))
    {
        if (DEV) show_debug_message("[TWITCH] config save FAILED: " + _path);
        return false;
    }

    if (DEV) show_debug_message("[TWITCH] config saved: cooldown="
        + string(global.tw_irc_cooldown_frames) + "f effect=" + string(global.tw_effect_secs) + "s");

    return true;

}
