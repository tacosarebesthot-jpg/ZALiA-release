/// @description  HUD_Step()
function HUD_Step() {


	var _x,_y, _xl,_yt;
	var _X_BASE = viewXL();
	var _Y1     = viewYT() + Y_LINE1;
	var _Y2     = viewYT() + Y_LINE2;


	can_draw_self = g.ChangeRoom_timer<=0 && global.HUD_state;


	XP_text  = get_xp_str(f.xp);     // XP current
	XP_text += "/";                  // XP Forward slash
	XP_text += get_xp_str(f.xpNext); // XP next


	// Next level-up stat icon
	if (0 
	&&  f.level_atk>=STAT_LEVEL_MAX 
	&&  f.level_mag>=STAT_LEVEL_MAX 
	&&  f.level_lif>=STAT_LEVEL_MAX )
	{
	    NextLevel_sprite = spr_Lives_icon;
	    NextLevel_xscale = -1;
	}
	else
	{
	         if (get_xp_next(STAT_ATK)==f.xpNext) NextLevel_sprite = global.SPR_ICON_ATK;
	    else if (get_xp_next(STAT_MAG)==f.xpNext) NextLevel_sprite = global.SPR_ICON_MAG;
	    else if (get_xp_next(STAT_LIF)==f.xpNext) NextLevel_sprite = global.SPR_ICON_LIF;
	    else                                      NextLevel_sprite = 0;
	    //else                                      NextLevel_sprite = spr_Text_WrongChar;
	    NextLevel_xscale = 1;
	}



	Lives_text = g.CHAR_TIMES+string(global.pc_lives);


	if (f.items&ITM_SKEY)
	{
	    Keys_text = g.CHAR_TIMES+"A";
	}
	else
	{
	    var _DUNGEON_NUM = val(f.dm_rando[?g.rm_name+STR_Dungeon+STR_Num], g.dungeon_num);
	    Keys_text = g.CHAR_TIMES+string(get_key_count(_DUNGEON_NUM));
	    //Keys_text = g.CHAR_TIMES+string(f.key_count);
	}






	var _SPELL = 0;
	if (f.spells)
	{
	         if (g.spell_ready)            _SPELL = g.spell_ready;
	    else if (p.SpellReady_flash_timer) _SPELL = spell_last_used();
	}

	if (_SPELL==SPL_FARY 
	&&  g.CuccoSpell2_Acquired 
	&&  g.CuccoSpell2_Option )
	{
	    SpellQueued_text = "CUCCO";
	}
	else
	{
	    SpellQueued_text = val(g.dm_Spell[?hex_str(_SPELL)+STR_Name], SpellQueued_NONE);
	}

	if (SpellQueued_text!=SpellQueued_NONE)
	{
	    SpellQueued_text = string_letters(SpellQueued_text);
	}


	SpellQueued_palidx = PI_MENU1;
	if (SpellQueued_text!=SpellQueued_NONE)
	{
	    if (p.SpellReady_flash_timer)
	    {
	        SpellQueued_palidx = p.dg_PI_SEQ[#$04,(p.SpellReady_flash_timer-1)&$3];
	    }
	    else if (g.mod_IndicateSpellUnaffordable 
	         &&  f.mp-get_spell_cost(g.spell_ready) < 0 )
	    {
	        SpellQueued_palidx = global.spell_unaffordable_pi;
	    }
	    else if (g.mod_IndicateSpellActive 
	         &&  g.spells_active & g.spell_ready )
	    {
	        SpellQueued_palidx  = global.spell_futile_pi;
	    }
	}






	MeterContainer_count_MP = cont_cnt_mp();
	MeterContainer_count_HP = cont_cnt_hp();




	MeterHead_xl_HP = _X_BASE + HP_X;
	MeterHead_yt_HP = _Y2;

	MeterHead_xl_MP = _X_BASE + MP_X;
	MeterHead_yt_MP = _Y2;


	MeterCont_xl_HP = MeterHead_xl_HP + 8;
	MeterCont_yt_HP = MeterHead_yt_HP;

	MeterCont_xl_MP = MeterHead_xl_MP + 8;
	MeterCont_yt_MP = MeterHead_yt_MP;


	MeterFill_can_draw_MP = f.mp!=0;
	MeterFill_can_draw_HP = f.hp!=0;

	MeterFill_w_MP = ceil(f.mp / MeterFill_AMOUNT_PER_PIXEL); // _w will be AT LEAST 1. ceil() rounds UP to nearest int
	MeterFill_w_HP = ceil(f.hp / MeterFill_AMOUNT_PER_PIXEL); // _w will be AT LEAST 1. ceil() rounds UP to nearest int


	MeterFill_xl_HP = MeterCont_xl_HP;
	MeterFill_yt_HP = MeterCont_yt_HP;

	MeterFill_xl_MP = MeterCont_xl_MP;
	MeterFill_yt_MP = MeterCont_yt_MP;




	Levels_xl = _X_BASE;
	Levels_yt = _Y1;

	Level_ATK_xl = Levels_xl + Level_ATK_XL;
	Level_MAG_xl = Levels_xl + Level_MAG_XL;
	Level_LIF_xl = Levels_xl + Level_LIF_XL;




	XP_xl = _X_BASE + XP_X;
	XP_yt = _Y2;




	NextLevel_can_draw = can_draw_self && global.HUD_state>=2 && NextLevel_sprite;
	NextLevel_x        = _X_BASE + NextLevel_X;
	NextLevel_y        = _Y2;
	NextLevel_y       += sprite_get_height(NextLevel_sprite)>>1;




	Lives_can_draw = global.HUD_state>=2;
	Lives_xl = _X_BASE + HP_X;
	Lives_yt = _Y1;

	Keys_xl  = Lives_xl;
	Keys_xl += $02<<3; // lives text + lives sprite
	Keys_xl += $03<<3; // padding
	Keys_yt  = _Y1;
	Keys_can_draw  = global.HUD_state>=2 && g.dungeon_num;


	// DEATH COUNTER: skull + number after the life level, the same spot in every side-view room.
	// HUD_deaths_update() (below) decides what the slot shows this frame; HUD_Draw only draws it.
	Deaths_can_draw = global.HUD_state>=2;
	Deaths_xl       = _X_BASE + Deaths_XL;
	Deaths_yt       = _Y1;
	HUD_deaths_update();



	SpellQueued_can_draw = global.HUD_state>=2 && g.mod_HUD_SPELL_READY;
	SpellQueuedIcon_xl = _X_BASE + SpellQueued_ICON_X;
	SpellQueuedIcon_yt = _Y1;
	SpellQueued_xl     = _X_BASE + SpellQueued_TEXT_X;
	SpellQueued_yt     = _Y1;







}



/// @description  HUD_deaths_num(count) -- the number the bar shows for a death count: a whole number, 999 at most
function HUD_deaths_num(_count) {
	return clamp(floor(_count), 0, 999);
}


/// @description  HUD_deaths_is_big(old, new) -- does the number pass 10, 50 or a full hundred on its way up? (both 0..999)
function HUD_deaths_is_big(_old, _new) {
	return (_old < 10 && _new >= 10) || (_old < 50 && _new >= 50) || ((_new div 100) > (_old div 100));
}


/// @description  HUD_deaths_guest_x(kind, number xl, old, new) -- left edge of the visitor's picture.
/// kind 1: the Bubble, 16 px wide, on the digits it lands on (centred when there are three).
/// kind 2: Ganon, 24 px wide with his head in columns 3-20, over the number that is coming.
function HUD_deaths_guest_x(_kind, _num_xl, _old, _new) {
	if (_kind == 1) return _num_xl + ((_old >= 100) ? 4 : 0);
	return _num_xl - ((_new >= 100) ? 0 : 2);
}


/// @description  HUD_deaths_init() -- from HUD_Create. The HUD is made new in every room, so all of this starts
/// over with the room. The one thing that outlives a room is global.hud_deaths_shown (g_Create).
function HUD_deaths_init() {

	// ---- what the slot shows this frame: set by HUD_deaths_update(), drawn by HUD_Draw_deaths()
	Deaths_eyes_red = false; // the skull's eyes: dark, or red from 10 deaths on
	Deaths_num_mode = 0;     // 0 the bar's own white digits   1 no number (the visitor sits on it)   2 plain red digits
	Deaths_text_old = "0";   // mode 2: the number before ...
	Deaths_text_new = "0";   //         ... and after
	Deaths_roll_px  = 0;     // mode 2: 0 the old number   1-6 the digits that change are that far on their way up   7 the new number
	Deaths_flat_row = 0;     // mode 2: row of spr_Deaths_digits = the game font in use
	Deaths_guest    = 0;     // 0 nobody   1 the Bubble   2 Ganon, mouth shut   3 Ganon, HA
	Deaths_guest_xl = 0;
	Deaths_guest_yt = 0;

	// ---- the reaction (OTHER -> SKULL REACTS)
	Deaths_react     = 0;    // 0 none   1 the Bubble stomps the number   2 Ganon laughs at it (the count passes 10, 50 or a hundred)
	Deaths_react_t   = 0;    // frames since it started
	Deaths_react_old = 0;    // the number it started from ...
	Deaths_react_new = 0;    // ... and the one it ends on
	Deaths_wait      = 0;    // frames the bar has been on screen with a higher count waiting
	Deaths_LEAD      = 30;   // ... and after this many the reaction starts: the old number stands for half a second first

	// The timetable at 60 frames a second, as drawn on the board (D_anim.py).   [0] the Bubble   [1] Ganon
	Deaths_T_HIT  = [ 11,  11]; // the visitor is down: no number, and the skull's eyes go by the new number
	Deaths_T_BACK = [ 16,  46]; // it lifts off: the old number is back, plain red
	Deaths_T_ROLL = [ 23,  54]; // it is clear of the digits: the ones that change roll up, 12 frames
	Deaths_T_NEW  = [ 35,  66]; // the new number stands, still red. From here on it is the bar's number
	Deaths_T_COOL = [ 75, 106]; // white again: calm. 1.27 s for the Bubble, 1.78 s for Ganon
	Deaths_ROLL_PX = [1,1,2,2,3,4,4,5,5,6,6,7];
	// Top edge of the visitor's picture, frame by frame, counted from the top of the screen with the bar's first
	// line at y 4. The Bubble (16x16, ink in rows 1-15): falls for 12 frames, lands 2 px deep, sits, lifts off.
	// It never gets below row 17 of the bar's 21.
	Deaths_BUBBLE_Y = [-16,-16,-15,-14,-13,-12,-10,-8,-6,-3,-1,2,  2,1,0,0,  -3,-5,-7,-9,-11,-12,-13,-14,-15,-16,-16,-16];
	// Ganon (24x26): falls for 12 frames, presses for 4, laughs three times (10 frames each: 5 HA, 5 shut), goes
	// back up. While he laughs he uses rows 1-19.
	Deaths_GANON_Y  = [-23,-22,-22,-21,-20,-18,-17,-15,-12,-10,-7,-4,  -3,-3,-4,-4,
	                   -4,-4,-4,-4,-4,-4,-4,-4,-4,-4,  -4,-4,-4,-4,-4,-4,-4,-4,-4,-4,  -4,-4,-4,-4,-4,-4,-4,-4,-4,-4,
	                   -7,-10,-12,-15,-17,-18,-20,-21,-22,-22,-23,-23];
	Deaths_T_LAUGH   = 16;   // Ganon's first HA
	Deaths_LAUGH_LEN = 10;

	// The plain red digits: spr_Deaths_digits has one row per game font, in this order (g_Create: global.dl_game_font)
	Deaths_FLAT_FONTS = [spr_Font1, spr_Font4, spr_Font5, spr_Font6, spr_Font7, spr_Font8, spr_Font9, spr_Font10];

	// ---- what HUD_Draw_deaths() last put on screen. The "hud" self-test takes its pictures by these.
	Deaths_drawn_n     = 0;  // how often the slot was drawn
	Deaths_drawn_t     = -1; // frame of the reaction, -1 at rest
	Deaths_drawn_kind  = 0;
	Deaths_drawn_mode  = 0;
	Deaths_drawn_roll  = 0;
	Deaths_drawn_eyes  = false;
	Deaths_drawn_guest = 0;
	Deaths_drawn_text  = "";
}


/// @description  HUD_deaths_update() -- once a step, from HUD_Step, after Deaths_can_draw / Deaths_xl / Deaths_yt.
/// The count is f.death_count. global.hud_deaths_shown is the number the bar has settled on:
///   -1            not known (game start, a save was just loaded): taken over without a show
///   = the count   at rest
///   < the count   Link died, or lost several lives at once to a quick game over. With the counter on screen and
///                 SKULL REACTS on, the bar shows the old number for half a second, then the visitor comes down
///                 and the number rolls to the new one. Only when the new number stands is it "shown".
/// A reaction belongs to this HUD instance: a room change, or the bar being hidden, drops it. If the number had
/// not rolled over yet, it plays again from the start once a bar is back; if it had, that bar is simply at rest.
/// No sound, no gameplay: the clock is the HUD's own step, so a pause menu does not hold it.
function HUD_deaths_update() {

	var _i;
	var _N  = HUD_deaths_num(f.death_count);
	var _ON = global.dbg_death_counter_show && Deaths_can_draw && global.hud_skull_reacts;


	if (!_ON 
	||  global.hud_deaths_shown<0 )
	{   // counter hidden, SKULL REACTS off, or a number that came from a save: take it over, nothing moves
	    global.hud_deaths_shown = _N;
	    Deaths_react = 0;
	    Deaths_wait  = 0;
	}
	else if (Deaths_react)
	{
	    if (!can_draw_self 
	    ||  _N!=Deaths_react_new )
	    {   // the bar went away, or the count changed again under it: drop this one (see above)
	        Deaths_react = 0;
	        Deaths_wait  = 0;
	    }
	    else
	    {
	        Deaths_react_t++;
	        if (Deaths_react_t==Deaths_T_NEW[Deaths_react-1])  global.hud_deaths_shown = Deaths_react_new;
	        if (Deaths_react_t>=Deaths_T_COOL[Deaths_react-1]) Deaths_react = 0;
	    }
	}
	else if (_N<global.hud_deaths_shown)
	{   // the count went DOWN (a second quest starts at 0 again): no show for that
	    global.hud_deaths_shown = _N;
	    Deaths_wait = 0;
	}
	else if (_N>global.hud_deaths_shown 
	     &&  can_draw_self )
	{
	    Deaths_wait++;
	    if (Deaths_wait>Deaths_LEAD)
	    {
	        Deaths_wait      = 0;
	        Deaths_react_old = global.hud_deaths_shown;
	        Deaths_react_new = _N;
	        Deaths_react     = 1;
	        if (HUD_deaths_is_big(Deaths_react_old,Deaths_react_new)) Deaths_react = 2;
	        Deaths_react_t   = 0;
	    }
	}
	else
	{   // at rest, or the bar is off screen: the half second starts when it is back
	    Deaths_wait = 0;
	}




	// ---- what the slot shows this frame
	Deaths_text     = string(global.hud_deaths_shown);
	Deaths_num_mode = 0;
	Deaths_roll_px  = 0;
	Deaths_eyes_red = global.hud_skull_reacts && global.hud_deaths_shown>=10;
	Deaths_guest    = 0;

	if (Deaths_react)
	{
	    var _K = Deaths_react-1;
	    var _T = Deaths_react_t;

	    Deaths_text_old = string(Deaths_react_old);
	    Deaths_text_new = string(Deaths_react_new);
	    if (_T<Deaths_T_HIT[_K]) Deaths_eyes_red = Deaths_react_old>=10;
	    else                     Deaths_eyes_red = Deaths_react_new>=10;

	         if (_T<Deaths_T_HIT[_K])  { Deaths_num_mode = 0;  Deaths_text = Deaths_text_old; }
	    else if (_T<Deaths_T_BACK[_K]) { Deaths_num_mode = 1; }
	    else if (_T<Deaths_T_ROLL[_K]) { Deaths_num_mode = 2;  Deaths_roll_px = 0; }
	    else if (_T<Deaths_T_NEW[_K])  { Deaths_num_mode = 2;  Deaths_roll_px = Deaths_ROLL_PX[_T-Deaths_T_ROLL[_K]]; }
	    else                           { Deaths_num_mode = 2;  Deaths_roll_px = 7; }

	    // the row of the plain red digits: the game font in use. A font the sheet does not have gets row 0.
	    var _FONT = global.dl_game_font[|global.game_font_idx];
	    Deaths_flat_row = 0;
	    for(_i=array_length(Deaths_FLAT_FONTS)-1; _i>0; _i--)
	    {
	        if (Deaths_FLAT_FONTS[_i]==_FONT)
	        {
	            Deaths_flat_row = _i;
	            break;//_i
	        }
	    }

	    if (Deaths_react==1)
	    {   // the Bubble. Off the top of its table it is still (or again) above the screen
	        if (_T<array_length(Deaths_BUBBLE_Y) 
	        &&  Deaths_BUBBLE_Y[_T]>-16 )
	        {
	            Deaths_guest    = 1;
	            Deaths_guest_xl = HUD_deaths_guest_x(1, Deaths_xl+8, Deaths_react_old,Deaths_react_new);
	            Deaths_guest_yt = (Deaths_yt-4) + Deaths_BUBBLE_Y[_T];
	        }
	    }
	    else if (_T<array_length(Deaths_GANON_Y))
	    {   // Ganon: HA for the first half of each of his three laughs
	        var _LT = _T-Deaths_T_LAUGH;
	        Deaths_guest = 2;
	        if (_LT>=0 
	        &&  _T<Deaths_T_BACK[1] 
	        &&  (_LT mod Deaths_LAUGH_LEN)<(Deaths_LAUGH_LEN div 2) )
	        {
	            Deaths_guest = 3;
	        }
	        Deaths_guest_xl = HUD_deaths_guest_x(2, Deaths_xl+8, Deaths_react_old,Deaths_react_new);
	        Deaths_guest_yt = (Deaths_yt-4) + Deaths_GANON_Y[_T];
	    }
	}
}
