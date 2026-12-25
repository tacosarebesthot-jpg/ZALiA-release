/// @description  Surface_Draw_End()
function Surface_Draw_End() {


	if (can_update_frame_)
	{
	    if (draw_clear_color!=-1)
	    {
	        // clear the entire screen with any color
	        draw_clear(draw_clear_color);
	        draw_clear_color = -1;
	    }
	    else
	    {
	        if (g.FallScene_timer>2)
	        {
	            draw_falling_scene();
	        }
        
        
        
        
	        if (g.MaskWideView 
	        &&  g.MaskWideView_w>0 )
	        {
	            draw_sprite_(spr_1x1_WHT,0, viewXL(),                 viewYT(), -1, g.MaskWideView_w,viewH(), p.C_BLK1);
	            draw_sprite_(spr_1x1_WHT,0, viewXR()-g.MaskWideView_w,viewYT(), -1, g.MaskWideView_w,viewH(), p.C_BLK1);
	        }
        
        
        
        
	        // Screenshake
	        if (ScreenShake_surf_xl!=0 
	        ||  ScreenShake_surf_yt!=0 )
	        {
	            var          _SURF = surface_create(application_surface_w,application_surface_h);
	            surface_copy(_SURF, 0,0, application_surface);
            
	            if (global.application_surface_draw_enable_state)
	            {
	                draw_clear_alpha(c_black,0);
	                draw_surface(_SURF, ScreenShake_surf_xl,ScreenShake_surf_yt);
	            }
	            else
	            {
	                surface_set_target(_SURF);
	                draw_clear_alpha(c_black,0);
	                draw_surface(application_surface, ScreenShake_surf_xl,ScreenShake_surf_yt);
	                surface_reset_target();
	                surface_copy(application_surface, 0,0, _SURF);
	            }
            
	            surface_free(_SURF);
	        }


	        // TWITCH "flip": mirror the frame HORIZONTALLY for the duration. Mirrors the
	        // screenshake present above (temp-surface copy -> redraw transformed), changing
	        // only the transform from a translate to a NEGATIVE x-scale. Draw-time only;
	        // the timed flag (global.tw_flip) is cleared on revert in twitch_tick.
	        // SCOPE FIX (NEEDS A VISUAL CHECK -- see below): this used to mirror the ENTIRE
	        // application_surface, which is why !flip broke the viewport on the Twitch capture
	        // rather than just mirroring the game. Now scoped to the view box.
	        //
	        // CAVEAT if this looks wrong: viewXL()/viewYT() are ROOM coordinates (XView/YView),
	        // while draw_surface_part_ext samples in application_surface PIXELS. Those two only
	        // line up while the view sits at room origin. If the mirrored region drifts or
	        // shows the wrong slice once the overworld scrolls, that's the cause -- swap the
	        // source rect to (0,0,application_surface_w,application_surface_h) and mirror about
	        // the surface centre instead.
	        if (variable_global_exists("tw_flip") && global.tw_flip)
	        {
	            // FIXED 2026-07-27. The old version left PERMANENT screen corruption --
	            // garbage that outlived the effect. Two bugs, and the caveat comment
	            // above had already predicted the first one:
	            //
	            // 1. WRONG COORDINATE SPACE. It sampled with viewXL()/viewYT()/viewW()/
	            //    viewH(), which are ROOM coordinates, while draw_surface_part_ext
	            //    samples in application_surface PIXELS. Those agree only while the
	            //    view sits at the room origin; anywhere else it grabbed the wrong
	            //    slice and stamped it in the wrong place -- which is why mirrored
	            //    scraps of HUD text ("0120", "FF") landed in the middle of the room.
	            //
	            // 2. IT WROTE THE MISTAKE BACK. The else-branch copied the composite into
	            //    application_surface. Anything the game does not redraw every frame
	            //    keeps that garbage FOREVER. Measured: artifacts still on screen 34s
	            //    after a 30s flip had expired.
	            //
	            // Now: mirror the WHOLE surface about its own centre in pixel space (no
	            // room/pixel mismatch is possible), and fully cover the destination so no
	            // stale pixel can survive. Partial-region mirroring caused this; don't
	            // reintroduce it without solving the coordinate-space problem first.
	            // WIDE-ROOM VIEWPORT FIX (owner 2026-09-16, from a key-3 mark in rmA_Action_Wide /
	            // _DthMt_1F): !flip and !party mirrored the frame LEFT, leaving a flat-background dead
	            // zone on the right. Cause: this mirrored about the CACHED application_surface_w/_h that
	            // Surface_Create read once at boot, but update_shaders_surf_resize() resizes the app
	            // surface afterward (retro-shader/CRT scale, display mode) -- a stale width mirrors the
	            // content about the wrong axis. Read the LIVE surface size; fall back only if it's gone.
	            var _sw = surface_exists(application_surface) ? surface_get_width(application_surface)  : application_surface_w;
	            var _sh = surface_exists(application_surface) ? surface_get_height(application_surface) : application_surface_h;

	            var          _FSURF = surface_create(_sw, _sh);
	            surface_copy(_FSURF, 0,0, application_surface); // pristine copy to sample from

	            if (global.application_surface_draw_enable_state)
	            {
	                // Draw-time only -- never touches application_surface, so nothing persists.
	                // ROOM-SPACE FIX (owner 2026-09-27, "view box is broken ... some areas are fine
	                // some are not"): this branch draws with the CAMERA applied (room coords), but
	                // the copy was placed in surface pixels at x=_sw. Right only while the camera
	                // sits at room x=0; in _WestA_00 (view at x=144) it cropped the frame to the
	                // left 70% and pushed the HUD off. Map the full surface onto the VIEW RECT.
	                draw_clear_alpha(c_black,0);
	                draw_surface_ext(_FSURF, viewXL() + viewW(), viewYT(), -viewW() / _sw, viewH() / _sh, 0, c_white,1);
	            }
	            else
	            {
	                // Full-surface overwrite. The draw_clear_alpha is what stops corruption
	                // sticking: every pixel of the target is written this frame.
	                surface_set_target(_FSURF);
	                draw_clear_alpha(c_black,0);
	                draw_surface_ext(application_surface, _sw,0, -1,1, 0, c_white,1);
	                surface_reset_target();
	                surface_copy(application_surface, 0,0, _FSURF);
	            }

	            surface_free(_FSURF);
	        }


	        // TWITCH "disco": brief HSV-cycling translucent overlay over the view. Draw-time
	        // ONLY (no palette/brightness state touched -> cannot corrupt the scene palette);
	        // the timed flag (global.tw_disco) is cleared on revert in twitch_tick, so it
	        // stops drawing on its own. Saves/restores colour+alpha to avoid leaking state.
	        if (variable_global_exists("tw_disco") && global.tw_disco)
	        {
	            var _disco_hue = (current_time div 24) mod 256;
	            var _disco_col = make_colour_hsv(_disco_hue, 200, 255);
	            var _disco_pa  = draw_get_alpha();
	            var _disco_pc  = draw_get_colour();
	            draw_set_alpha(0.30);
	            draw_set_colour(_disco_col);
	            draw_rectangle(viewXL(),viewYT(), viewXL()+viewW(),viewYT()+viewH(), false);
	            draw_set_colour(_disco_pc);
	            draw_set_alpha(_disco_pa);
	        }
	    }
	}








	// srf_app_paused_frame: Save a copy of a frame for when pausing the app.
	if (can_update_frame_)
	{
	    if(!surface_exists(srf_app_paused_frame)) srf_app_paused_frame = surface_create(application_surface_w,application_surface_h);
	    surface_copy(srf_app_paused_frame, 0,0, application_surface);
	}
	else if (surface_exists(srf_app_paused_frame))
	{
	    surface_copy(application_surface, 0,0, srf_app_paused_frame);
	}









	// GUI -------------------------------------------------------------
	// ---------------------------------------------------------
	// Rando Key Stats
	if (can_draw_keys) draw_key_stats();
	// Rando Hints
	if (can_draw_hints) draw_rando_hints();


	if (g.dev_invState&$FF8)
	{   // Invulnerability(dev only) State
	    dev_draw_invState();
	}

	if (global.RenderFrameDelay_state 
	&&  global.RenderFrameDelay_timer )
	{   // Draw the state of the Frame Delay option
	    draw_RenderFrameDelay_state();
	}

	// Draw the App Paused Icon
	dev_draw_app_paused_icon();
	//debug_draw_data();

	// Draw app frame count
	dev_draw_app_frame_count();

	// Draw the app version
	if (AppVersion_can_draw)
	{
	    draw_sprite_(spr_1x1_WHT,0, AppVersion_xl,AppVersion_yt, -1, (string_length(AppVersion_TEXT)<<8)+(AppVersion_PAD<<1), 8+(AppVersion_PAD<<1), c_black);
	    draw_text_(AppVersion_xl+AppVersion_PAD, AppVersion_yt+AppVersion_PAD, AppVersion_TEXT);
	}

	// HECKLER NAME TAG (Gainey 09-18 chat 3:21:31: "heckler should show the chatter name
	// as the mob name but it dont"). !flame/!heckler tag their Blaze with chatter_name;
	// nothing ever drew it. Float it over the flame in the game's own NES font, filtered
	// to FONT_LAYOUT (a Twitch name char the font lacks would draw the wrong-char tile).
	tw_nemesis_tag_draw(); // NEMESIS (12-25)
	if (instance_exists(Blaze01))
	{
	    with (Blaze01)
	    {
	        if (!variable_instance_exists(id, "chatter_name")) continue;
	        var _nt_raw = string_upper(string(chatter_name));
	        var _nt = "";
	        for (var _nti = 1; _nti <= string_length(_nt_raw) && string_length(_nt) < 12; _nti++)
	        {
	            var _ntc = string_char_at(_nt_raw, _nti);
	            if (_ntc != " " && string_pos(_ntc, FONT_LAYOUT) > 1) _nt += _ntc;
	        }
	        if (_nt == "") continue;
	        var _nt_w  = string_length(_nt) << 3;
	        var _nt_xl = clamp(xc - (_nt_w >> 1), viewXL(), viewXR() - _nt_w);
	        var _nt_yt = max(viewYT(), yt - 10);
	        draw_sprite_(spr_1x1_WHT,0, _nt_xl - 1, _nt_yt - 1, -1, _nt_w + 2, 10, c_black);
	        draw_text_(_nt_xl, _nt_yt, _nt);
	    }
	}








	// ------------------------------------------------------------------------------------
	/*
	var _xl0, _text;
	var _W0 = viewW() - ($6<<3);
	var _xl = viewXL() + ($2<<3);
	var _yt = viewYT() + ($8<<3);;
	for(var _i=0; _i<g.dl_RandomOG_SIZE; _i++)
	{
	    _text = hex_str(_i)+":"+hex_str(g.dl_RandomOG[|_i]);
	    draw_text_(_xl,_yt, _text);
    
	    _xl0 = viewXL() + ($2<<3);
	    _xl += (string_length(_text)+1)<<3;
	    if (_xl+(string_length(_text)<<3)>_xl0+_W0)
	    {
	        _xl  = _xl0;
	        _yt += $3<<3;
	    }
	}
	*/



	//can_update_frame_ = can_update_frame();








	// Trying to set up a system to flip through previews of rooms
	//preview_scene();




	/* // Convert 1024x1024 spritesheet images to smaller images. Getting rid of unused rows.
	if (keyboard_check_pressed(vk_f7))
	{
	    var _i,_j,_k, _idx, _dk;
	    var _xl1,_yt1, _xl2,_yt2;
	    var _creator_name, _char_name;
	    var _spritesheet1,_spritesheet2;
	    var _color1, _palette;
	    var _pos, _str;
	    var _COLOR1 = c_fuchsia;
	    var _COUNT1 = val(g.pc.dm_spritesheets[?STR_Set+STR_Count]);
	    var _FRAME_W1 = $40;
	    var _FRAME_H1 = $40;
	    var _dl_rows = ds_list_create();
	    ds_list_add(_dl_rows,$0,$1,$2,$3,$5,$6,$7,$8,$9,$E);
	    var _COUNT2 = ds_list_size(_dl_rows);
	    var _SURF_W = _FRAME_W1*$10;
	    var _SURF_H = _FRAME_H1*_COUNT2;
	    var _ss_surf = surface_create(_SURF_W,_SURF_H);
    
	    for(_i=0; _i<1; _i++)
	    //for(_i=1; _i<_COUNT1; _i++)
	    {
	        _dk =       val(g.pc.dm_spritesheets[?hex_str(_i)+STR_Datakey], STR_undefined);
	        _spritesheet1 = g.pc.dm_spritesheets[?_dk+STR_Sprite];
	        if (is_undefined(_spritesheet1)) continue;//_i
        
	        _creator_name = val(g.pc.dm_spritesheets[?hex_str(_i)+STR_Creator], STR_undefined);
	        _creator_name = string_lettersdigits(_creator_name);
	        _char_name    = val(g.pc.dm_spritesheets[?hex_str(_i)+STR_Name],    STR_undefined);
	        _char_name    = string_lettersdigits(_char_name);
        
	        _palette      = g.pc.dm_spritesheets[?_dk+STR_Palette];
        
	        surface_set_target(_ss_surf);
	        draw_clear_alpha(c_black,0);
        
	        for(_j=0; _j<_COUNT2; _j++)
	        {
	            _yt1 = _FRAME_H1 * _dl_rows[|_j];
	            _yt2 = _FRAME_H1 * _j;
	            for(_k=0; _k<$10; _k++)
	            {
	                _xl1 = _FRAME_W1 * _k;
	                _xl2 = _xl1;
                
	                draw_sprite_part_(_spritesheet1,0, _xl1,_yt1, _FRAME_W1,_FRAME_H1, _xl2,_yt2);
	                if (_dl_rows[|_j]==$2) draw_sprite_part_(_spritesheet1,0, _xl1,_FRAME_H1*$4, _FRAME_W1,_FRAME_H1, _xl2,_yt2);
	                //if(!_j && _k==$F)      draw_sprite_part_(_spritesheet1,0, _xl1,_FRAME_H1*$F, _FRAME_W1,_FRAME_H1, _xl2,_yt2);
	            }
	        }
        
	        if(!is_undefined(_palette))
	        {
	            _xl1 = _SURF_W - _FRAME_W1;
	            _yt1 = _SURF_H - _FRAME_H1;
	            for(_j=0; _j<3; _j++)
	            {
	                _yt2 = _yt1 + (3*_j);
	                for(_k=0; _k<3; _k++)
	                {
	                    _pos  = _j * (COL_PER_PAL<<1);
	                    _pos += 2;
	                    _pos += _k<<1;
	                    _pos += 1; // because string
	                    _idx = string_copy(_palette, _pos, 2);
	                    _idx = str_hex(_idx);
	                    _color1 = p.dl_COLOR[|_idx];
                    
	                    _xl2 = _xl1 + (2*_k);
	                    draw_sprite_(spr_1x1_WHT,0, _xl2,_yt2, -1, 2,2, _color1);
	                }
	            }
	        }
        
	        draw_point_colour(        0,        0, _COLOR1);
	        draw_point_colour(_SURF_W-1,        0, _COLOR1);
	        draw_point_colour(        0,_SURF_H-1, _COLOR1);
	        draw_point_colour(_SURF_W-1,_SURF_H-1, _COLOR1);
        
	        _spritesheet2 = sprite_create_from_surface(_ss_surf, 0,0,_SURF_W,_SURF_H, false,false,0,0);
	        surface_reset_target();
	        _str = string(_i);
	        if (_i<10) _str = "0"+_str;
	        sprite_save(_spritesheet2, 0, "PCSpritesheet_"+_str+"_"+_char_name+".png");
	        //sprite_save(_spritesheet2, 0, "PCSpritesheet_"+hex_str(_i)+"_"+_char_name+".png");
	        //sprite_save(_spritesheet2, 0, "PCSpritesheet_"+_creator_name+"_"+_char_name+".png");
	        sprite_delete(_spritesheet2);
	    }
    
	    surface_reset_target();
	    surface_free(_ss_surf);
	    ds_list_destroy(_dl_rows); _dl_rows=undefined;
	}
	*/







}
