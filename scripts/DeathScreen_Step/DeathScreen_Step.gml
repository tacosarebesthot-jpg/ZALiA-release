/// @description  DeathScreen_Step()
function DeathScreen_Step() {


	if (deathScreenEndTimer)
	{
	    deathScreenEndTimer--;
	    if(!deathScreenEndTimer)
	    {
	        f.death_count++;
	        // INFINITE LIVES (Lane 10-28 Discord: "an infinite life mode that I can toggle, so that people
	        // don't feel so bad killing link all the time and making me game over"): the death still
	        // happens and the area restarts, but the count never drops, so no game over and no XP penalty.
	        if (variable_global_exists("tw_inf_lives") && global.tw_inf_lives)
	        {
	            global.tw_toast       = tw_pick(["INFINITE LIVES: no life lost", "FREE DEATH. NO LIFE LOST.", "NO LIFE LOST. DIE AGAIN.", "NO LIFE LOST. ON THE HOUSE", "NO LIFE LOST. ONLY PRIDE."]);
	            global.tw_toast_timer = 180;
	        }
	        else
	        {   global.pc_lives--;  }

	        // VS CHAT MODE scoreboard: a death while chat is hostile is a point
	        // for chat. Counted here rather than derived from death_count so a
	        // mid-run toggle can't retroactively award kills for earlier deaths.
	        if (variable_global_exists("tw_vs_mode") && global.tw_vs_mode)
	        {
	            if (!variable_global_exists("tw_vs_kills")) global.tw_vs_kills = 0;
	            global.tw_vs_kills++;
	            // on-stream scoreboard moment: the kill toast rides the standard
	            // twitch toast draw, and twitch_tick ages it even across the death
	            // screen (it runs unconditionally near the top of g_Step).
	            switch (global.tw_vs_kills)
	            {
	                case 1:   global.tw_toast = "CHAT KILL! x1. GAME ON.";    break;
	                case 10:  global.tw_toast = "CHAT KILL! x10. GO OUTSIDE"; break;
	                case 69:  global.tw_toast = "CHAT KILL! x69. NICE.";      break;
	                case 100: global.tw_toast = "CHAT KILL! x100. YOU WIN.";  break;
	                default:  global.tw_toast = string_replace(tw_pick(["CHAT KILL!  x{N}", "CHAT KILL!  x{N}", "CHAT KILL! x{N}. EZ.", "CHAT {N}, LINK 0"]), "{N}", string(global.tw_vs_kills)); break;
	            }
	            global.tw_toast_timer = 240;
	        }
	        // assists on the death toast (round 10c): who last hurt / helped within 90 s.
	        // 09-30: names the VERB and keeps a per-chatter kill tally ("!SWARM  KILLS: 3", !kills).
	        // (It was written "KILL #3"; the sprite font has no "#", so the plate read "KILL 3".)
	        var _chat_killed = variable_global_exists("tw_last_hurter") && global.tw_last_hurter != "" && current_time - global.tw_last_hurter_t < 90000;
	        if (_chat_killed)
	        {
	            var _kn = tw_kills_add(global.tw_last_hurter);
	            tw_run_add("KILL_" + string_lower(string(global.tw_last_hurter))); // RUN CARD (12-25): this save, not this session
	            var _dt_sub = "";
	            if (variable_global_exists("tw_last_hurt_verb") && global.tw_last_hurt_verb != "")
	            {
	                var _kt = "KILLS: " + string(_kn);
	                switch (_kn) { case 1: _kt = "FIRST BLOOD"; break; case 3: _kt = "HAT TRICK"; break; case 10: _kt = "KILL 10. EZ."; break; case 69: _kt = "69. NICE."; break; }
	                _dt_sub = "!" + string_upper(string(global.tw_last_hurt_verb)) + "  " + _kt;
	            }
	            else if (variable_global_exists("tw_last_helper") && global.tw_last_helper != "" && current_time - global.tw_last_helper_t < 90000)
	                _dt_sub = "HEALED BY " + string(global.tw_last_helper);
	            tw_toast_push("KILLED BY: " + string(global.tw_last_hurter), _dt_sub, "win");
	            // one death, one credit -- the next one needs a fresh hurt. Kept on the LAST life:
	            // the game-over screen's GG/EZ callout reads it next and clears it there.
	            if (global.pc_lives > 0) global.tw_last_hurter = "";
	        }
	        // ROCKET LEAGUE (round 11): the apology plate. Random so the same death never reads
	        // the same way twice. Pushed AFTER the assists plate so the credit line stays on top.
	        // The grawlix is "%&*!" and not "$#@%!" -- $ # @ are not in the sprite font
	        // (FONT_LAYOUT) and tw_font_clean would drop them, leaving a bare "%!".
	        // A round death number (1, 50, 69, 100, 420) gets its own plate, once a save, whatever GAME TOASTS says.
	        var _dj_on = variable_global_exists("tw_death_jokes") && global.tw_death_jokes && global.pc_lives > 0;
	        var _dj_exact = _dj_on ? tw_death_exact_line() : "";
	        if (_dj_exact != "")
	        {   tw_toast_push(_dj_exact, "", "warn", "egg");  }
	        else if (variable_global_exists("tw_rl") && global.tw_rl)
	        {
	            static _rl_sorry = [["WHOOPS...", ""], ["SORRY!", ""], ["NOOOO!", ""], ["%&*!", ""], ["MY BAD...", ""], ["MY FAULT.", ""], ["OMG!", ""], ["OKAY.", ""], ["WOW!", ""], ["I GOT IT!", ""], ["DEFENDING...", ""], ["HOLY COW!", ""], ["SIIIICK!", ""], ["CLOSE ONE!", ""], ["THIS IS ROCKET LEAGUE!", ""], ["WHAT A SAVE!", "WHAT A SAVE! WHAT A SAVE!"]];
	            var _rs = _rl_sorry[irandom(array_length(_rl_sorry) - 1)];
	            if (global.pc_lives == 1 && irandom(1) == 0) _rs = ["ONE. MORE. LIFE.", ""];
	            else if (_chat_killed && irandom(1) == 0)    _rs = ["NICE BUMP!", ""];
	            tw_toast_push(_rs[0], _rs[1], "warn");
	        }
	        // DEATH JOKES (12-09): 1 death in 4 gets a gag plate (GAME TOASTS setting). Not on top of the
	        // Rocket League apology, and not on the last life -- the game over screen has its own line.
	        else if (variable_global_exists("tw_death_jokes") && global.tw_death_jokes && global.pc_lives > 0 && irandom(3) == 0)
	        {   tw_toast_push(tw_death_plate_line(), "", "warn", "game");  }
	        // (!challenge used to be cleared here; it now survives a death on purpose -- the entry is
	        //  tagged keep_on_death in twitch_apply and tw_effects_clear_all honours that.)
	        if (global.pc_lives>0) room_goto_(rmB_NextLife);
	        else         room_goto_(rmB_GameOver);
	    }
	}




	if (deathFlashTimer 
	&&  g.timer_b==g.timer_b_DURATION1 ) // timer_b_DURATION1=$14, tmr_b resets at -1. So this happens every 21 frames
	{
	        deathFlashTimer--;
	    if(!deathFlashTimer)
	    {
	        deathScreenEndTimer = DEATH_SCREEN_END_DUR; // DEATH_SCREEN_END_DUR = 3
	    }
	}

	if (counter==DEATH_FLASH_TIMER_START_CUE) // DEATH_FLASH_TIMER_START_CUE = 4
	{
	    deathFlashTimer = DEATH_FLASH_TIMER_DUR; // DEATH_FLASH_TIMER_DUR = 7
	}

	counter++;







}
