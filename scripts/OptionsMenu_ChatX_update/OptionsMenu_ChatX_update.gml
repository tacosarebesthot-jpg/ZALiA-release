/// @description  OptionsMenu_ChatX_update()
function OptionsMenu_ChatX_update() {

	// CHAT EXTRAS (TWITCH sub-page, owner 10-14). On/off rows flip on confirm; value rows
	// step with left/right, same split as OptionsMenu_Twitch_update (do NOT fold pressedH
	// into confirm, that is what made the value rows one-directional once).
	// Every change goes straight to twitch_config.txt via twitch_config_save().

	var _i;

	var _InputConfirm_pressed = a_button_pressed || start_button_pressed; // xbox A / START
	var _HORIZONTAL = bit_dir(gui_tmr_cursor_h());

	var _SOUND1 = CURSOR_SOUND1;
	var _SOUND2 = CONFIRM_SOUND1;

	if(!timer)
	{
	    if (Backout_requested
	    ||  (ChatX_cursor==ChatX.BACK && _InputConfirm_pressed) )
	    {
	        aud_play_sound(BACK_SOUND1);
	        timer = DURATION1;
	        Twitch_cursor = Twitch.EXTRAS;
	        menu_state = menu_state_TWITCH;
	        exit; // !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
	    }
	}

	if(!timer2)
	{
	    if (select_button_pressed
	    ||  Input.pressedV )
	    {
	        var _DIR = sign_(select_button_pressed || Input.Down_pressed);
	        for(_i=0; _i<ChatX.COUNT; _i++)
	        {
	            ChatX_cursor += _DIR;
	            ChatX_cursor += ChatX.COUNT;
	            ChatX_cursor  = ChatX_cursor mod ChatX.COUNT;
	            if (OptionsMenu_option_is_avail(menu_state_CHAT_EXTRAS,ChatX_cursor))
	            {
	                aud_play_sound(_SOUND1);
	                break;//_i
	            }
	        }
	        timer2 = DURATION2;
	        exit; // !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
	    }
	}

	switch(ChatX_cursor){

	    // FIRST-USE HINT: tw_help_line toast the first time a verb lands (first_use_hint=)
	    case ChatX.HINT:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_first_use_hint")) global.tw_first_use_hint = false;
	        global.tw_first_use_hint = !global.tw_first_use_hint;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // 1UP REMINDER: minutes on the last life before the !1up toast, 0 = off (oneup_nudge=)
	    case ChatX.ONEUP:{
	    if (_HORIZONTAL != 0)
	    {
	        if (!variable_global_exists("tw_oneup_nudge_min")) global.tw_oneup_nudge_min = 0;
	        global.tw_oneup_nudge_min = clamp(global.tw_oneup_nudge_min + _HORIZONTAL, 0, 30);
	        global.tw_oneup_nudge_frames = 0;
	        twitch_config_save();
	        aud_play_sound(_SOUND1);
	        timer = DURATION0;
	    }
	    break;}

	    // SWARM CAP: live enemies at which !swarm refuses, 4..40 in steps of 2 (swarm_cap=)
	    case ChatX.SWARM_CAP:{
	    if (_HORIZONTAL != 0)
	    {
	        if (!variable_global_exists("tw_swarm_cap")) global.tw_swarm_cap = 14;
	        global.tw_swarm_cap = clamp(global.tw_swarm_cap + _HORIZONTAL * 2, 4, 40);
	        twitch_config_save();
	        aud_play_sound(_SOUND1);
	        timer = DURATION0;
	    }
	    break;}

	    // TOASTY: 1 in N finishers (toasty_1in=), 0 = off, 2..50. Owner 11-08: "should be 1 in X,
	    // not every play of the MK things" -- the old 50% read as nearly every time.
	    case ChatX.TOASTY:{
	    if (_HORIZONTAL != 0)
	    {
	        if (!variable_global_exists("tw_toasty_1in")) global.tw_toasty_1in = 10;
	        var _t1 = global.tw_toasty_1in + _HORIZONTAL;
	        if (_t1 == 1) _t1 = (_HORIZONTAL > 0) ? 2 : 0; // 1 in 1 would be every time: OFF <-> 1 IN 2
	        global.tw_toasty_1in = clamp(_t1, 0, 50);
	        twitch_config_save();
	        aud_play_sound(_SOUND1);
	        timer = DURATION0;
	    }
	    break;}

	    // MK2 ANNOUNCER: FIGHT / FINISH HIM / EXCELLENT samples (announcer=)
	    case ChatX.ANNOUNCER:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_announcer")) global.tw_announcer = true;
	        global.tw_announcer = !global.tw_announcer;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // BABALITY: percent chance a flawless is a Babality when not shrunk, steps of 5 (babality=)
	    case ChatX.BABALITY:{
	    if (_HORIZONTAL != 0)
	    {
	        if (!variable_global_exists("tw_babality_pct")) global.tw_babality_pct = 15;
	        global.tw_babality_pct = clamp(global.tw_babality_pct + _HORIZONTAL * 5, 0, 100);
	        twitch_config_save();
	        aud_play_sound(_SOUND1);
	        timer = DURATION0;
	    }
	    break;}

	    // CHAT BETS: !bet while a boss is up (bets=)
	    case ChatX.BETS:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_bets_on")) global.tw_bets_on = true;
	        global.tw_bets_on = !global.tw_bets_on;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // BOUNTIES: !bounty <enemy> N (bounty=), off by default
	    case ChatX.BOUNTY:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_bounty_on")) global.tw_bounty_on = false;
	        global.tw_bounty_on = !global.tw_bounty_on;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // NO MERCY: chat may use !challenge (challenge=), on by default. Lane 11-06 1:31: with INFINITE
	    // LIVES on there is no game over, so a challenge only ends when he leaves the palace. Owner
	    // 11-08: give him a setting to disable it. Turning it OFF also ends a running challenge.
	    case ChatX.CHALLENGE:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_challenge_on")) global.tw_challenge_on = true;
	        global.tw_challenge_on = !global.tw_challenge_on;
	        if (!global.tw_challenge_on && variable_global_exists("tw_challenge") && global.tw_challenge)
	        {   global.tw_challenge = false;  } // its tw_active entry sees this, ends, and its restore clears the flip
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // FAST MUSIC: music speeds up while !speed / !meth runs (fast_music=), on by default.
	    // Owner 11-08: "needs a toggleable option, I know it would annoy me". tw_fast_music_tick
	    // puts the pitch back to normal on the next frame when this goes OFF mid-effect.
	    case ChatX.FASTMUSIC:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_fast_music")) global.tw_fast_music = true;
	        global.tw_fast_music = !global.tw_fast_music;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // KAHN HECKLES (kahn=), 12-09: Shao Kahn taunts at bosses, on by default.
	    case ChatX.KAHN:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_kahn")) global.tw_kahn = true;
	        global.tw_kahn = !global.tw_kahn;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // VS SCREEN (vs_screen=), 12-09: LINK VS <BOSS> banner, on by default.
	    case ChatX.VSSCREEN:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_vs_screen")) global.tw_vs_screen = true;
	        global.tw_vs_screen = !global.tw_vs_screen;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // DEATH JOKES (death_jokes=), 12-09: game over / death gag lines, on by default.
	    case ChatX.DEATHJOKES:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_death_jokes")) global.tw_death_jokes = true;
	        global.tw_death_jokes = !global.tw_death_jokes;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // CAMEO MOBS (cameo=), 12-09: guest enemies matched to the music, on by default.
	    // GRAVEYARD, GRAVES RISE (12-24): the game over screen
	    case ChatX.YARD:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        global.go_yard = !global.go_yard;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    case ChatX.YARDRISE:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        global.go_yard_rise = !global.go_yard_rise;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // 12-25: ROOM GRAVES, NEMESIS, RUN CARD flip on confirm; CHAT MOOD and POPUPS AT ONCE step with left/right
	    case ChatX.GRAVES:
	    case ChatX.NEMESIS:
	    case ChatX.RUNCARD:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (ChatX_cursor == ChatX.GRAVES)       global.tw_graves     = !global.tw_graves;
	        else if (ChatX_cursor == ChatX.NEMESIS) global.tw_nemesis_on = !global.tw_nemesis_on;
	        else                                    global.tw_run_card   = !global.tw_run_card;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    case ChatX.MOOD:
	    case ChatX.POPUPS:{ if (timer) break;
	    if (_HORIZONTAL != 0)
	    {
	        var _is_mood = (ChatX_cursor == ChatX.MOOD), _v12 = _is_mood ? global.tw_mood_mode : global.tw_toast_max;
	        var _n12 = clamp(_v12 + _HORIZONTAL, _is_mood ? 0 : 1, _is_mood ? 2 : 3);
	        if (_n12 == _v12) break;
	        if (_is_mood) global.tw_mood_mode = _n12; else global.tw_toast_max = _n12;
	        timer = DURATION0;
	        twitch_config_save();
	        aud_play_sound(_SOUND1);
	    }
	    break;}

	    case ChatX.CAMEO:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_cameo")) global.tw_cameo = true;
	        global.tw_cameo = !global.tw_cameo;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // XMAS MODE (xmas=), 12-16: the Christmas bundle in season, on by default.
	    case ChatX.XMAS:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_xmas_on")) global.tw_xmas_on = true;
	        global.tw_xmas_on = !global.tw_xmas_on;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // NAVI VOICE (navi_voice=), 12-18: the rare "hey, listen" on a chat command, on by default.
	    case ChatX.XMASMUSIC:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        global.tw_xmas_music = !global.tw_xmas_music;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    case ChatX.NAVI:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_navi_voice")) global.tw_navi_voice = true;
	        global.tw_navi_voice = !global.tw_navi_voice;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // HELP CARD: !help / !commands draw the full card over the game (help_card=), off by default
	    // (10-24 VOD 0:55:51, the card blocked Lane's screen mid-fight)
	    case ChatX.HELPCARD:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_help_card")) global.tw_help_card = false;
	        global.tw_help_card = !global.tw_help_card;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // COMMAND PRICES: chat commands cost points when the economy is on (cmd_prices=), on by default
	    // (10-24 VOD 0:13:18, Lane: "I don't want them to cost anything" -- but he wants the bets)
	    case ChatX.PRICES:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_cmd_prices")) global.tw_cmd_prices = true;
	        global.tw_cmd_prices = !global.tw_cmd_prices;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // INFINITE LIVES: the life count never drops (inf_lives=), off by default
	    // (Lane 10-28 Discord: "an infinite life mode that I can toggle, so that people don't feel so bad killing link")
	    case ChatX.INFLIVES:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tw_inf_lives")) global.tw_inf_lives = false;
	        global.tw_inf_lives = !global.tw_inf_lives;
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // 12-19 TEXT TO SPEECH (scripts/tts). TTS flips on confirm, the other three step with left/right.
	    case ChatX.TTS:{ if (timer) break;
	    if (_InputConfirm_pressed)
	    {
	        if (!variable_global_exists("tts_on")) global.tts_on = false;
	        global.tts_on = !global.tts_on;
	        if (!global.tts_on) tts_stop(); /* turning it off also silences a line being read */
	        twitch_config_save();
	        aud_play_sound(_SOUND2);
	        timer = DURATION1;
	    }
	    break;}

	    // TTS WHO: 0 MODS / 1 SUBS+VIPS / 2 EVERYONE (tts_who=)
	    case ChatX.TTS_WHO:{
	    if (_HORIZONTAL != 0)
	    {
	        if (!variable_global_exists("tts_who")) global.tts_who = 0;
	        global.tts_who = clamp(global.tts_who + _HORIZONTAL, 0, 2);
	        twitch_config_save();
	        aud_play_sound(_SOUND1);
	        timer = DURATION0;
	    }
	    break;}

	    // TTS VOLUME: 0..100 in steps of 10 (tts_volume=)
	    case ChatX.TTS_VOLUME:{
	    if (_HORIZONTAL != 0)
	    {
	        if (!variable_global_exists("tts_volume")) global.tts_volume = 70;
	        global.tts_volume = clamp(global.tts_volume + _HORIZONTAL * 10, 0, 100);
	        tts_apply();
	        twitch_config_save();
	        aud_play_sound(_SOUND1);
	        timer = DURATION0;
	    }
	    break;}

	    // TTS VOICE: cycles the installed voices, wraps around (tts_voice= stores the index)
	    case ChatX.TTS_VOICE:{
	    if (_HORIZONTAL != 0)
	    {
	        if (!variable_global_exists("tts_voice")) global.tts_voice = 0;
	        var _vn = tts_voice_count();
	        if (_vn > 0)
	        {
	            global.tts_voice = (global.tts_voice + _HORIZONTAL + _vn) mod _vn;
	            tts_apply();
	            twitch_config_save();
	        }
	        aud_play_sound(_SOUND1);
	        timer = DURATION0;
	    }
	    break;}

	    case ChatX.BACK:{ break;} // handled above with Backout_requested
	}

}
