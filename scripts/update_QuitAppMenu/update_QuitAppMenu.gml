/// @description  update_QuitAppMenu()
function update_QuitAppMenu() {


	with(g.QUIT_APP_MENU)
	{   // --------------------------------------------------------------------------------
	    switch(sub_state)
	    {   // ---------------------------------------------------------------------------------------------
	        case sub_state_IDLE_CLOSED:{ // ---------------------------------------------------------------------------------------------
	        will_go_to_continuesave = false;
	        // title / file select: the first press asks, a second one within 3 s closes the game
	        var _front = (room==rmB_Title || room==rmB_FileSelect);
	        var _combo = ((Input.GP_Other5_held && Input.GP_Other6_held && Input.GP_Magic_held) || tws_hook("tws_combo"));
	        var _fresh = _combo && !(variable_instance_exists(id,"quit_combo_was") && quit_combo_was);
	        quit_combo_was = _combo;
	        quit_arm = (_front && variable_instance_exists(id,"quit_arm")) ? max(0, quit_arm-1) : 0;
	        if (timer){timer--; break;}
        
	        /*
	        if (g.gui_state==g.gui_state_NONE 
	        ||  g.gui_state==g.gui_state_PAUSE 
	        ||  g.gui_state==g.gui_state_LEVEL_UP 
	        ||  g.gui_state==g.gui_state_DIALOGUE1 
	        ||  g.gui_state==g.gui_state_DIALOGUE2 
	        ||  g.gui_state==g.gui_state_DIALOGUE3 )
	        */
	        if (g.gui_state!=g.gui_state_QUIT_APP)
	        {
	            if (room==rmB_Title 
	            ||  room==rmB_FileSelect 
	            ||  (g.room_type=="A" && isVal(g.gui_state, g.gui_state_NONE,g.gui_state_PAUSE,g.gui_state_LEVEL_UP,g.gui_state_DIALOGUE1,g.gui_state_DIALOGUE2,g.gui_state_DIALOGUE3)) )
	            //||  (g.room_type=="C" && !g.overworld.dest_dist) 
	            {
	                var _qual = ((Input.GP_Other5_held && Input.GP_Other6_held && Input.GP_Magic_held) || tws_hook("tws_combo")); // hold RT + hold LT + hold Select
	                if(!_qual 
	                &&  (keyboard_check_pressed(vk_escape) || tws_hook("tws_esc")) 
	                && !g.Fullscreen_toggled ) // toggling fullscreen can happen earlier in the frame, window_get_fullscreen() will not be accurate here
	                {
	                    _qual = true;
	                    _fresh = true;
	                    //with(PaletteEditor) _qual = state!=state_EDIT1A && state!=state_EDIT1B && state!=state_BGR_COLOR; // exiting these Dev_PalettePicker states gets priority
	                }
                
	                if (_qual)
	                {
	                    if (room==rmB_Title
	                    ||  room==rmB_FileSelect )
	                    {
	                        if (_fresh) // a held combination counts once
	                        {
	                            if (quit_arm > 0)
	                            {
	                                //sdm("update_QuitAppMenu() -> case sub_state_IDLE_CLOSED -> game_end()");
	                                dev_bugprobe_quit_sink_log("update_QuitAppMenu_IDLE_CLOSED_game_end");
	                                game_end(); // Quit app
	                                return true;
	                            }
	                            quit_arm = 180;
	                        }
	                    }
	                    else
	                    {
	                        QuitAppMenu_trigger_open();
	                    }
	                }
	            }
            
            
	            return false;
	        }
	        break;}//case sub_state_IDLE_CLOSED
        
        
        
        
        
	        // ---------------------------------------------------------------------------------------------
	        case sub_state_OPENING1:{ // ---------------------------------------------------------------------------------------------
	        if (timer){timer--; break;}
        
	        aud_play_sound(get_audio_theme_track(dk_OpenGUI));
        
	        timer = 2;
	        sub_state = sub_state_OPENING_ANIM;
	        break;}//case sub_state_OPENING1
        
        
        
        
        
	        // ---------------------------------------------------------------------------------------------
	        case sub_state_OPENING_ANIM:{ // ---------------------------------------------------------------------------------------------
	        if (timer){timer--; break;}
        
	        QuitAppMenu_udp();
        
	            anim_frame++;
	        if (anim_frame==ANIM_FRAMES_DEF)
	        {
	            timer = 0;
	            sub_state = sub_state_OPEN1;
	        }
	        break;}//case sub_state_OPENING_ANIM
        
        
        
        
        
	        // ---------------------------------------------------------------------------------------------
	        case sub_state_OPEN1:{ // ---------------------------------------------------------------------------------------------
	        if (timer){timer--; break;}
        
	        var _val;
        
	        QuitAppMenu_udp();
        
	        var _CONFIRM = Input.Pause_pressed;
	        //var _CONFIRM =(Input.Pause_held && !(Input.heldPrev&Input.S)) 
	        //             || keyboard_check_pressed(vk_enter);
	        var _CANCEL  = Input.GP_Other1_pressed  // gp2: xbox 'B'
	                    || (keyboard_check_pressed(vk_escape) || tws_hook("tws_esc"));
	        if (_CONFIRM 
	        ||  _CANCEL )
	        {
	            if (_CONFIRM 
	            &&  cursor_option )
	            {
	                if (room==rmB_Title
	                ||  room==rmB_FileSelect )
	                {
	                    //sdm("update_QuitAppMenu() -> case sub_state_OPEN1 -> game_end()");
	                    dev_bugprobe_quit_sink_log("update_QuitAppMenu_OPEN1_game_end");
	                    game_end(); // Quit app
	                }
	                else
	                {
	                    anim_frame    = 0;
	                    cnt_draw_rows = 0;
	                    cursor_option = 0;
                    
	                    with(global.OPTIONS_MENU) sub_state = sub_state_IDLE_CLOSED;
	                    with(global.OPTIONS_MENU) gui_state_backup = 0;
	                    gui_state_backup = 0;
	                    g.gui_state = g.gui_state_NONE;
                    
	                    timer = 0;
	                    sub_state = sub_state_IDLE_CLOSED;
                    
                    
	                    global.pc.state = global.pc.state_DEAD;
	                    global.pc.can_draw_self = false;
                    
                    
	                    _val = global.dm_save_file_settings[?dk_ForceQuitPenalty];
	                    if (is_undefined(_val)  // If there was no choice made in the rando setup
	                    ||  _val )              // The choice that was made in the rando setup. 1: Normal penalty, 0: No penalty
	                    //if (get_saved_value(f.file_num, STR_Rando+"_UP_A"+STR_XP+"_Penalty", true))
	                    //if(!get_saved_value(f.file_num, STR_Rando+STR_Active, false) 
	                    //||  get_saved_value(f.file_num, STR_Rando+"_UP_A"+STR_XP+"_Penalty", true) )
	                    {
	                        f.xp = round(f.xp*g.mod_Gameover_XP_PENALTY);
	                        f.xp = clamp(f.xp, 0,XP_MAX);

	                        // PENALTY ON: a forced ("quick") game over costs all remaining
	                        // lives and counts each as a death. The HUD + companion stream
	                        // tracker read f.death_count / global.pc_lives, so this is what
	                        // makes the counters climb. When the GAME OVER WARPING PENALTY
	                        // option is OFF (the "don't punish quick game over" state,
	                        // dk_ForceQuitPenalty==0) we SKIP this -> the quick reset is a
	                        // free warp: no death counted, no life lost. A NORMAL death
	                        // (DeathScreen_Step, via rmB_Death) is unaffected.
	                        // Record the WARPED portion alongside the total, so the
	                        // companion can say "12 deaths (4 real, 8 warped)".
	                        // Without this split death_count silently mixes "times
	                        // you died" with "lives forfeited to a quick reset",
	                        // and one warp can add 3 at once.
	                        f.death_count_warped += global.pc_lives;
	                        f.death_count += global.pc_lives;
	                        global.pc_lives = 0;
	                    }
                    
	                    //sdm("update_QuitAppMenu() -> case sub_state_IDLE_CLOSED -> game_end()");
	                    Audio.mus_rm_body = 0; // Need to do this so ContinueScreen music will play
                    
	                    dev_bugprobe_quit_sink_log("update_QuitAppMenu_OPEN1_will_go_to_continuesave");
	                    will_go_to_continuesave = true;
	                    // Seems like the combination of get_saved_value() and room_goto_() can crash the app so I moved room_goto_(rmB_ContinueSave) to sub_state_CLOSING3
	                    //room_goto_(rmB_ContinueSave);
	                }
                
	                //break;//case sub_state_OPEN1
	            }
            
            
	            timer = 0;
	            sub_state = sub_state_CLOSING1; // Start close menu
	            break;//case sub_state_OPEN1
	        }
        
        
        
	        if (abs(bit_dir(gui_tmr_cursor_v()))  // 0,1
	        ||  Input.Magic_pressed )
	        {
	            cursor_option ^= $1;
	            aud_play_sound(get_audio_theme_track(dk_CursorSpellMenu));
	            break;//case sub_state_OPEN1
	        }        
	        break;}//case sub_state_OPEN1
        
        
        
        
        
	        // ---------------------------------------------------------------------------------------------
	        case sub_state_CLOSING1:{ // ---------------------------------------------------------------------------------------------
	        if (timer){timer--; break;}
        
	        // Closing menu.
	        QuitAppMenu_udp();
        
	        aud_play_sound(get_audio_theme_track(dk_OpenGUI));
	        timer = 0;
	        sub_state = sub_state_CLOSING_ANIM;
	        break;}//case sub_state_CLOSING1
        
        
        
        
        
	        // ---------------------------------------------------------------------------------------------
	        case sub_state_CLOSING_ANIM:{ // ---------------------------------------------------------------------------------------------
	        if (timer){timer--; break;}
        
	        if (anim_frame)
	        {
	            QuitAppMenu_udp();
	        }
	        else
	        {
	            timer = 0;
	            sub_state = sub_state_CLOSING3;
	        }
        
	        anim_frame--;
	        break;}//case sub_state_CLOSING_ANIM
        
        
        
        
        
	        // ---------------------------------------------------------------------------------------------
	        case sub_state_CLOSING3:{ // ---------------------------------------------------------------------------------------------
	        if (timer){timer--; break;}
        
	        anim_frame    = 0;
	        cnt_draw_rows = 0;
	        cursor_option = 0;
	        // NO: back to where the menu came from. Not OPTIONS (FORCE GAMEOVER opens this menu and closes itself).
	        g.gui_state   = isVal(gui_state_backup, g.gui_state_PAUSE,g.gui_state_LEVEL_UP,g.gui_state_DIALOGUE1,g.gui_state_DIALOGUE2,g.gui_state_DIALOGUE3) ? gui_state_backup : g.gui_state_NONE;
        
	        if (will_go_to_continuesave) room_goto_(rmB_ContinueSave);
	        will_go_to_continuesave = false;
        
	        timer = 0;
	        sub_state = sub_state_IDLE_CLOSED;
	        break;}//case sub_state_CLOSING3
	    }//switch(sub_state)
	}//with(g.QUIT_APP_MENU)


	return true;







}
