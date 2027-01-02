/// @description  Input_System()
function Input_System(_fake = undefined) { // _fake: the self-test's event


	var _al = is_undefined(_fake) ? async_load : _fake;
	var _TYPE = _al[?"event_type"];
	var _SLOT = _al[?"pad_index"];
	if(!is_undefined(_TYPE) 
	&& !is_undefined(_SLOT) )
	{
	    switch(_TYPE)
	    {
	        // =========================================================================
	        // ------------------------------------------------------------------
	        case "gamepad discovered":{
	        // player 1's own pad coming back takes over again; with two of one model the old slot number wins
	        if (_SLOT != gamepad_slot_p2 && pad_home_guid != "" && (pad_away || _SLOT == pad_home_slot) && input_pad_guid(_SLOT) == pad_home_guid)
	        {
	            if (gamepad_slot != _SLOT) input_pad_clear_held(); // whatever the stand-in pad was holding
	            gamepad_slot = _SLOT;
	            pad_away     = false;
	        }
	        else if (gamepad_slot==-1) gamepad_slot = _SLOT;
	        // CO-OP P2 is NOT auto-captured on connect anymore. The old auto-bind of the
	        // first "extra" slot made a single physical controller that enumerates as TWO
	        // gamepad slots (e.g. a PS4 pad through DS4Windows = native DS4 + emulated
	        // XInput) drive BOTH players: the phantom 2nd slot mirrored P1. P2 now joins
	        // ONLY by a deliberate, NON-mirrored button press on a separate pad, handled
	        // in Input_update_p2(). Never bind gamepad_slot_p2 here.

	        show_debug_message("gamepad discovered"+", slot: "+string(_SLOT)+", gamepad name: "+gamepad_get_description(_SLOT));

	        // Re-apply a saved hand-calibrated SDL mapping for this pad, if one exists.
	        var _guid = gamepad_get_guid(_SLOT);
	        var _sdlmap = dm_UserInputConfig[?_guid+"_sdlmap"];
	        if (!is_undefined(_sdlmap))
	        {   gamepad_test_mapping(_SLOT, _sdlmap);
	            show_debug_message("  re-applied calibrated mapping for guid "+string(_guid));
	        }
        
	        gamepad_set_axis_deadzone(   _SLOT, 0.5); // Set the "deadzone" for the axis
	        gamepad_set_button_threshold(_SLOT, 0.1); // Set the "threshold" for the triggers
        
        
	        // only the pad in use sets the name and the layout: a second pad leaves player 1's buttons alone
	        if (gamepad_slot == _SLOT) input_pad_layout(_SLOT);
	        break;}//case "gamepad discovered"
        
        
        
        
        
        
	        // =========================================================================
	        // ------------------------------------------------------------------
	        case "gamepad lost":{
	        show_debug_message("gamepad lost"+", slot: "+string(_SLOT)+", gamepad name: "+gamepad_get_description(_SLOT));
	        // 09-30 review: a pad dropping mid-run used to be silent on screen (keyboard still works,
	        // so the game just "stopped listening"). A "system" plate: GAME TOASTS is OFF by
	        // default, and filed under that this warning never showed for anyone.
	        if (gamepad_slot == _SLOT || gamepad_slot_p2 == _SLOT)
	        {   tw_toast_push((gamepad_slot_p2 == _SLOT && gamepad_slot != _SLOT) ? "P2 CONTROLLER LOST" : "CONTROLLER LOST", "plug it in or use the keyboard", "warn", "system");  }
        
	        if (gamepad_slot == _SLOT)
	        {
	            input_pad_clear_held(); // buttons held at the moment of the loss stayed held for good
	            if (!pad_away) { pad_away = true; pad_home_slot = _SLOT; pad_home_guid = gamepad_guid; } // a lost stand-in does not become home
	            gamepad_slot = input_pad_other(_SLOT); // another connected pad takes over, with its own layout
	            if (gamepad_slot != -1) input_pad_layout(gamepad_slot);
	        }
	        if (gamepad_slot_p2 == _SLOT) // CO-OP P2: release the fairy's pad if it unplugs
	        {   gamepad_slot_p2 = -1;  }
	        break;}//case "gamepad lost"
	    }//switch(_TYPE)
	}







}


/// @description  input_pad_layout(slot) -- (Input) name the pad in use and load its saved layout, else the default one
function input_pad_layout(_SLOT) {

	gamepad_name = gamepad_get_description(_SLOT);
	gamepad_guid = input_pad_guid(_SLOT);

        var _num = dm_UserInputConfig[?gamepad_name+"_gamepad_num"];
        if(!is_undefined(_num))
        {
            var _DATAKEY = "gamepad"+hex_str(_num)+"_gp_";
            
            GP_right  = val(dm_UserInputConfig[?_DATAKEY+"right"],  GP_right_DEFAULT);
            GP_left   = val(dm_UserInputConfig[?_DATAKEY+"left"],   GP_left_DEFAULT);
            GP_down   = val(dm_UserInputConfig[?_DATAKEY+"down"],   GP_down_DEFAULT);
            GP_up     = val(dm_UserInputConfig[?_DATAKEY+"up"],     GP_up_DEFAULT);
            //                                                                      //
            GP_magic  = val(dm_UserInputConfig[?_DATAKEY+"magic"],  GP_magic_DEFAULT);
            GP_pause  = val(dm_UserInputConfig[?_DATAKEY+"pause"],  GP_pause_DEFAULT);
            //                                                                      //
            GP_jump   = val(dm_UserInputConfig[?_DATAKEY+"jump"],   GP_jump_DEFAULT);
            GP_attack = val(dm_UserInputConfig[?_DATAKEY+"attack"], GP_attack_DEFAULT);
            //                                                                      //
            GP_other1 = val(dm_UserInputConfig[?_DATAKEY+"other1"], GP_other1_DEFAULT);
            GP_other2 = val(dm_UserInputConfig[?_DATAKEY+"other2"], GP_other2_DEFAULT);
            GP_other3 = val(dm_UserInputConfig[?_DATAKEY+"other3"], GP_other3_DEFAULT);
            GP_other4 = val(dm_UserInputConfig[?_DATAKEY+"other4"], GP_other4_DEFAULT);
            GP_other5 = val(dm_UserInputConfig[?_DATAKEY+"other5"], GP_other5_DEFAULT);
            GP_other6 = val(dm_UserInputConfig[?_DATAKEY+"other6"], GP_other6_DEFAULT);
            //                                                                      //
            GP_spell_next = val(dm_UserInputConfig[?_DATAKEY+"spell_next"], GP_spell_next_DEFAULT);
            GP_spell_prev = val(dm_UserInputConfig[?_DATAKEY+"spell_prev"], GP_spell_prev_DEFAULT);
            //                                                                      //
            GP_jukebox_next = val(dm_UserInputConfig[?_DATAKEY+"jukebox_next"], GP_jukebox_next_DEFAULT);
            GP_jukebox_prev = val(dm_UserInputConfig[?_DATAKEY+"jukebox_prev"], GP_jukebox_prev_DEFAULT);
            //                                                                      //
            //show_debug_message("_gamepad_num "+hex_str(_num)+", "+_DATAKEY);
            //show_debug_message("GP_magic "+string(GP_magic)+", GP_magic_DEFAULT "+string(GP_magic_DEFAULT)+", gp_shoulderlb "+string(gp_shoulderlb));
            //show_debug_message("GP_magic==GP_magic_DEFAULT: "+string(GP_magic==GP_magic_DEFAULT)+", GP_magic==gp_shoulderlb: "+string(GP_magic==gp_shoulderlb));
        }
        else
        {
            gamepad_set_default();
        }
}

/// @description  input_pad_guid(slot) -- global.tws_guids: the self-test's stand-in, by slot number.
function input_pad_guid(_slot) {
	if (variable_global_exists("tws_guids") && is_struct(global.tws_guids)) return global.tws_guids[$ string(_slot)] ?? "";
	return gamepad_get_guid(_slot);
}

/// @description  input_pad_clear_held() -- (Input) a pad that is gone holds no buttons
function input_pad_clear_held() {
	static _names = ["Right", "Left", "Down", "Up", "Magic", "Spell_Next", "Spell_Prev", "Jukebox", "Jukebox_Next", "Jukebox_Prev",
		"Pause", "Attack", "Jump", "Other1", "Other2", "Other3", "Other4", "Other5", "Other6"];
	for (var _i = 0; _i < array_length(_names); _i++)
	{
		variable_instance_set(id, "GP_" + _names[_i] + "_pressed",  false);
		variable_instance_set(id, "GP_" + _names[_i] + "_held",     false);
		variable_instance_set(id, "GP_" + _names[_i] + "_released", false);
	}
	GP_pressed = false; GP_held = false; GP_released = false;
}

/// @description  input_pad_other(lost) -- a connected pad that can take over from the lost one, else -1.
/// Player 2's pad stays his. global.tws_pads: the self-test's stand-in for the connected slots.
function input_pad_other(_lost) {
	var _list = [];
	if (variable_global_exists("tws_pads") && is_array(global.tws_pads)) _list = global.tws_pads;
	else for (var _d = 0; _d < gamepad_get_device_count(); _d++) if (gamepad_is_connected(_d)) array_push(_list, _d);
	for (var _i = 0; _i < array_length(_list); _i++) if (_list[_i] != _lost && _list[_i] != gamepad_slot_p2) return _list[_i];
	return -1;
}
