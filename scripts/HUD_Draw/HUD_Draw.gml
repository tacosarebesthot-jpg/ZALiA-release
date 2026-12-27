/// @description  HUD_Draw()
function HUD_Draw() {


	if(!can_draw_self) exit; // !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!




	// ----------------------------------------------------------------------------------
	var _i;




	pal_swap_set(global.palette_image, PI_MENU1);


	// ----------------------------------------------------------------------------------
	// MAGIC & LIFE METERS  -----------------------------------------------------

	// MAGIC METER -----------------------------
	// Magic Amount
	if (MeterFill_can_draw_MP)
	{
	    draw_sprite_(spr_1x1_WHT,0, MeterFill_xl_MP,MeterFill_yt_MP, -1, MeterFill_w_MP,METER_H, MeterFill_COLOR_MP);
	}

	// Meter Head && Container Boxes
	for(_i=MeterContainer_count_MP-1; _i>=0; _i--)
	{   draw_sprite_(MeterCont_SPRITE_MP,0, MeterCont_xl_MP+(_i<<3), MeterCont_yt_MP);  } // Container Boxes
	    draw_sprite_(MeterHead_SPRITE_MP,0, MeterHead_xl_MP,         MeterHead_yt_MP);    // Meter Head
	//


	// LIFE METER ------------------------------
	// Life Amount
	if (MeterFill_can_draw_HP)
	{
	    draw_sprite_(spr_1x1_WHT,0, MeterFill_xl_HP,MeterFill_yt_HP, -1, MeterFill_w_HP,METER_H, MeterFill_COLOR_HP);
	}

	// Meter Head && Container Boxes
	for(_i=MeterContainer_count_HP-1; _i>=0; _i--)
	{   draw_sprite_(MeterCont_SPRITE_HP,0, MeterCont_xl_HP+(_i<<3), MeterCont_yt_HP);  } // Container Boxes
	    draw_sprite_(MeterHead_SPRITE_HP,0, MeterHead_xl_HP,         MeterHead_yt_HP);    // Meter Head
	//




	// ----------------------------------------------------------------------------------
	// LEVELS  ---------------------------------------------------------------
	// Attack level
	draw_spr_aligned(global.SPR_ICON_ATK, Level_ATK_xl,Levels_yt,  -1,-1);
	draw_text_(Level_ATK_xl+8,Levels_yt, string(f.level_atk), -1,-1);

	// Magic level
	draw_spr_aligned(global.SPR_ICON_MAG, Level_MAG_xl,Levels_yt,  -1,-1);
	draw_text_(Level_MAG_xl+8,Levels_yt, string(f.level_mag), -1,-1);

	// Life level
	draw_spr_aligned(global.SPR_ICON_LIF, Level_LIF_xl,Levels_yt,  -1,-1);
	draw_text_(Level_LIF_xl+8,Levels_yt, string(f.level_lif), -1,-1);




	// ----------------------------------------------------------------------------------
	// XP  -------------------------------------------------------------------
	draw_text_(XP_xl,XP_yt, XP_text, -1,-1);


	// Next level-up stat icon
	if (NextLevel_can_draw)
	{
	    draw_sprite_(NextLevel_sprite,0, NextLevel_x,NextLevel_y, -1, NextLevel_xscale);
	}




	// -------------------------------------------------------------------
	//  LIVES & KEYS  ------------------------------------------------
	// Lives ----------------------------
	if (Lives_can_draw)
	{
	    draw_spr_aligned(spr_Lives_icon, Lives_xl,Lives_yt, -1,-1, -1, -1);
	    draw_text_(Lives_xl+8,Lives_yt, Lives_text, -1,-1);
	}
	// Keys -----------------------------
	if (Keys_can_draw)
	{
	    draw_spr_aligned(spr_Key_icon, Keys_xl,Keys_yt, -1,-1);
	    draw_text_(Keys_xl+8,Keys_yt, Keys_text, -1,-1);
	}
	// Deaths ---------------------------
	// On-screen HUD death-counter: default OFF. Player toggle: OPTIONS -> OTHER ->
	// DEATH COUNTER (saved in prefs since 09-30); DEV TOOLS -> OVERLAYS flips the same flag.
	// The tracker window has the full readout; this is the in-game one. Since 12-23 it is a small
	// skull and the number in a slot of their own after the life level (it was the text "D:N" next
	// to lives/keys), and with OTHER -> SKULL REACTS on it reacts when the count goes up.
	if (global.dbg_death_counter_show)
	{
	    if (Deaths_can_draw)
	    {
	        HUD_Draw_deaths();
	    }
	}


	pal_swap_reset();




	// -------------------------------------------------------------------
	if (SpellQueued_can_draw)
	{
	    draw_spr_aligned(SpellQueued_ICON_SPR, SpellQueuedIcon_xl,SpellQueuedIcon_yt, -1,-1, PI_MENU1);
	    draw_text_(SpellQueued_xl,SpellQueued_yt, SpellQueued_text, -1, SpellQueued_palidx);
	}




	// -------------------------------------------------------------------
	// MAP-NAME LABEL (relocated here from Surface_Draw_GUI_End on 2026-06-23).
	// Only with OTHER -> ROOM NAME on SHOW (12-26, owner; hidden by default).
	// Drawn with the bar's own sprite-font routine draw_text_() at native (1x) scale and
	// PI_MENU1 palette, so it matches LIFE/MAGIC/LEVEL/KEYS text exactly.
	// RIGHT-ALIGNED to the bar's right edge (viewXR() == viewXL()+viewW()) on the top line
	// (Levels_yt == _Y1). Moved here 2026-06-23 from the LEFT edge: the QuestTimer draws at
	// the LEFT edge top line (global.QuestTimer_xl == $4, yt == global.HUD_YOFF1 ==_Y1, see
	// update_QuestTimer.gml / Surface_Draw_GUI_End.gml) and the map label was covering it.
	// The stat cluster (meters/levels/XP/lives/keys) is horizontally CENTERED, so the bar's
	// far-right region is the genuinely empty slot — nothing else draws there.
	// draw_text_ is the bar's fixed-width sprite font (8px per glyph), and has no built-in
	// halign, so we right-align manually: label_width = string_length*8, draw x = right edge
	// - label_width - 2 (small inset). On a very long name the text just grows leftward into
	// the empty right region; it stays clear of the centered cluster in practice.
	// On the overworld (room_type=="C") it appends the area name in (parentheses) — '(' ')'
	// are in FONT_LAYOUT, unlike '[' ']' — only when present. draw_text_ upper-cases and
	// safely substitutes a glyph for any unsupported char, so this never throws.
	// To revert: restore _map_xl = Levels_xl + 2 (and the old top-right block in
	// Surface_Draw_GUI_End.gml).
	if (global.hud_room_name && instance_exists(g) && variable_instance_exists(g, "rm_name"))
	{
	    var _map_label = string(g.rm_name);
	    if (variable_instance_exists(g, "room_type") && g.room_type == "C"
	    &&  variable_instance_exists(g, "area_name"))
	    {
	        _map_label += " (" + string(g.area_name) + ")";
	    }
	    // Right edge of the bar (same source viewXR() uses: viewXL()+viewW()). The bar font
	    // is fixed-width 8px/glyph, so width == length*8. Subtract it + a 2px inset to right-
	    // align. Levels_yt is set every HUD_Step (== the bar's top text line, _Y1).
	    var _map_w  = string_length(_map_label) * 8;
	    var _map_xl = viewXR() - _map_w - 2;   // right-aligned, small inset from the right edge
	    var _map_yt = Levels_yt;               // share the bar's top text line
	    draw_text_(_map_xl, _map_yt, _map_label, -1, PI_MENU1);
	}




	/*
	// -------------------------------------------------------------------
	if (g.DoubleJump_state 
	&&  f.items&ITM_FTHR )
	{
	    if (g.pc.jump_tokens)
	    {
	        _x = (viewXL()+X_BASE)-($4<<3);
	        _y = _Y1+8;
	        draw_sprite_(spr_Item_Feather_1a,0, _x,_y, PI_MOB_ORG);
	    }
	}
	*/




	/*
	/// HUD_Draw()


	if(!can_draw_self) exit; // !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!




	// ----------------------------------------------------------------------------------
	var _i, _x,_y, _w,_h;
	var _xscale = 1;
	var _text;

	var _X_BASE = viewXL();
	//var _X_BASE = viewXL() + X_BASE;
	var _Y1     = viewYT() + Y_LINE1;
	var _Y2     = viewYT() + Y_LINE2;




	pal_swap_set(p.palette_image, PI_MENU1);


	// ----------------------------------------------------------------------------------
	// MAGIC & LIFE METERS  -----------------------------------------------------

	// MAGIC METER -----------------------------
	_x = _X_BASE + MP_X + 8;
	_y = _Y2;

	// Magic Amount
	if (MeterFill_can_draw_MP)
	{
	    draw_sprite_(spr_1x1_WHT,0, _x,_y, -1, MeterFill_w_MP,METER_H, MeterFill_COLOR_MP);
	}

	// Meter Head && Container Boxes
	for(_i=MeterContainer_count_MP-1; _i>=0; _i--)
	{   draw_sprite_(METER_CONT_SPR_MP,0, _x+(_i<<3),_y);  } // Container Boxes
	    draw_sprite_(METER_HEAD_SPR_MP,0, _x-8,      _y);    // Meter Head
	//


	// LIFE METER ------------------------------
	_x = _X_BASE + HP_X + 8;
	_y = _Y2;

	// Life Amount
	if (MeterFill_can_draw_HP)
	{
	    draw_sprite_(spr_1x1_WHT,0, _x,_y, -1, MeterFill_w_HP,METER_H, MeterFill_COLOR_HP);
	}

	// Meter Head && Container Boxes
	for(_i=MeterContainer_count_HP-1; _i>=0; _i--)
	{   draw_sprite_(METER_CONT_SPR_HP,0, _x+(_i<<3),_y);  } // Container Boxes
	    draw_sprite_(METER_HEAD_SPR_HP,0, _x-8,      _y);    // Meter Head
	//




	// ----------------------------------------------------------------------------------
	// LEVELS  ---------------------------------------------------------------
	_y = _Y1;

	// Attack level
	_x = _X_BASE + Level_ATK_X;
	draw_spr_aligned(global.SPR_ICON_ATK, _x,_y,  -1,-1);
	draw_text_(_x+8,_y, string(f.level_atk), -1,-1);

	// Magic level
	_x = _X_BASE + Level_MAG_X;
	draw_spr_aligned(global.SPR_ICON_MAG, _x,_y,  -1,-1);
	draw_text_(_x+8,_y, string(f.level_mag), -1,-1);

	// Life level
	_x = _X_BASE + Level_LIF_X;
	draw_spr_aligned(global.SPR_ICON_LIF, _x,_y,  -1,-1);
	draw_text_(_x+8,_y, string(f.level_lif), -1,-1);




	// ----------------------------------------------------------------------------------
	// XP  -------------------------------------------------------------------
	_x = _X_BASE + XP_X;
	_y = _Y2;
	draw_text_(_x,_y, XP_text, -1,-1);


	// Next level-up stat icon
	if (global.HUD_state>=2 
	&&  NextLevel_sprite )
	{
	    _x = _X_BASE + XPNextIcon_X;
	    draw_spr_aligned(NextLevel_sprite, _x,_y, -1,-1, -1, NextLevel_sprite_xscale);
	}




	// -------------------------------------------------------------------
	//  LIVES & KEYS  ------------------------------------------------
	var _x1 = _X_BASE + HP_X;
	if (global.HUD_state>=2)
	{
	    // lives
	    _x = _x1;
	    _y = _Y1;
	    draw_spr_aligned(spr_Lives_icon, _x,_y, -1,-1, -1, -1);
	    _x += 8;
	    draw_text_(_x,_y, Lives_text, -1,-1);
	    _x1 += $05<<3; // for keys position
	    //_x1 += 4;
    
	    // keys
	    if (g.dungeon_num) // if in a dungeon
	    {
	        _x = _x1;
	        _y = _Y1;
	        draw_spr_aligned(spr_Key_icon, _x,_y, -1,-1);
	        _x += 8;
	        draw_text_(_x,_y, Keys_text, -1,-1);
	    }
	}


	pal_swap_reset();




	// -------------------------------------------------------------------
	if (global.HUD_state>=2 
	&&  g.mod_HUD_SPELL_READY )
	{
	    _x = _X_BASE + SpellQueued_ICON_X;
	    _y = _Y1;
	    draw_spr_aligned(SpellQueued_ICON_SPR, _x,_y, -1,-1, PI_MENU1);
    
	    _x = _X_BASE + SpellQueued_TEXT_X;
	    draw_text_(_x,_y, SpellQueued_text, -1, SpellQueued_palidx);
	}
	*/



}



/// @description  HUD_Draw_deaths() -- the death counter's slot: skull, number, and the visitor while a reaction plays.
/// Called by HUD_Draw inside its pal_swap_set(.., PI_MENU1) block, so every picture comes out in the bar's own
/// colours: the spr_Deaths_* sprites are drawn on the palette's placeholders (white / red / blue; their black is
/// $010101, which the swap leaves alone). What to draw was worked out by HUD_deaths_update() in this frame's step.
function HUD_Draw_deaths() {

	var _i, _ca,_cb, _x;
	var _NUM_XL = Deaths_xl+8; // the digits start one cell after the skull


	// the skull: dark eyes, red eyes from 10 deaths on
	if (Deaths_eyes_red) draw_spr_aligned(spr_Deaths_icon_red, Deaths_xl,Deaths_yt, -1,-1);
	else                 draw_spr_aligned(spr_Deaths_icon,     Deaths_xl,Deaths_yt, -1,-1);


	// the number
	if (Deaths_num_mode==0)
	{   // at rest, and while the visitor is still on its way down: the bar's own digits
	    draw_text_(_NUM_XL,Deaths_yt, Deaths_text, -1,-1);
	}
	else if (Deaths_num_mode==2)
	{   // after the visitor: plain red digits without the blue edge, one cell of spr_Deaths_digits each.
	    // A digit that changes rolls up: the old one leaves through the top of its 7 rows, the new one
	    // comes in from below. Compared from the left, as written: 99 -> 100 rolls 9>1, 9>0 and brings a 0.
	    var _LEN_A = string_length(Deaths_text_old);
	    var _LEN_B = string_length(Deaths_text_new);
	    for(_i=1; _i<=max(_LEN_A,_LEN_B); _i++)
	    {
	        _ca = -1; // -1: no digit in this place
	        _cb = -1;
	        if (_i<=_LEN_A) _ca = ord(string_char_at(Deaths_text_old,_i)) - ord("0");
	        if (_i<=_LEN_B) _cb = ord(string_char_at(Deaths_text_new,_i)) - ord("0");
	        _x = _NUM_XL + ((_i-1)<<3);

	        if (_ca==_cb 
	        ||  Deaths_roll_px<=0 )
	        {
	            HUD_Draw_deaths_digit(_ca, 0,7, _x,Deaths_yt);
	        }
	        else if (Deaths_roll_px>=7)
	        {
	            HUD_Draw_deaths_digit(_cb, 0,7, _x,Deaths_yt);
	        }
	        else
	        {
	            HUD_Draw_deaths_digit(_ca, Deaths_roll_px,7-Deaths_roll_px, _x,Deaths_yt);
	            HUD_Draw_deaths_digit(_cb, 0,Deaths_roll_px,                _x,Deaths_yt+(7-Deaths_roll_px));
	        }
	    }
	}


	// the visitor, in front of the number
	switch(Deaths_guest)
	{
	    case 1:{draw_sprite_(spr_Deaths_bubble,0, Deaths_guest_xl,Deaths_guest_yt); break;}
	    case 2:{draw_sprite_(spr_Deaths_ganon1,0, Deaths_guest_xl,Deaths_guest_yt); break;}
	    case 3:{draw_sprite_(spr_Deaths_ganon2,0, Deaths_guest_xl,Deaths_guest_yt); break;}
	}


	// what is on screen now (the "hud" self-test takes its pictures by these)
	Deaths_drawn_n++;
	Deaths_drawn_t     = -1;
	if (Deaths_react) Deaths_drawn_t = Deaths_react_t;
	Deaths_drawn_kind  = Deaths_react;
	Deaths_drawn_mode  = Deaths_num_mode;
	Deaths_drawn_roll  = Deaths_roll_px;
	Deaths_drawn_eyes  = Deaths_eyes_red;
	Deaths_drawn_guest = Deaths_guest;
	Deaths_drawn_text  = Deaths_text;
}


/// @description  HUD_Draw_deaths_digit(digit, top row, rows, x, y) -- rows of one plain red digit out of
/// spr_Deaths_digits: 10 digits across, 8 px each, one row of 8 px per game font. digit -1 draws nothing.
function HUD_Draw_deaths_digit(_digit, _top, _rows, _x, _y) {
	if (_digit<0 || _digit>9 || _rows<=0) exit;
	draw_sprite_part_(spr_Deaths_digits,0, _digit<<3,(Deaths_flat_row<<3)+_top, 8,_rows, _x,_y);
}
