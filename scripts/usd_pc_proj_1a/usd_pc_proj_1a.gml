/// @description  usd_pc_proj_1a()
function usd_pc_proj_1a() {


	// 98C0
	GO_udp_1(); // drawX=x; drawY=y; xScale=facingDir;

	can_draw_self = true;

	var      _BEAM = type_bits & BIT_BEM1;
	var      _FIRE = type_bits & BIT_FIR1;

	     if (_BEAM) GO_set_sprite(id,dl_sprites[|0]); // Beam
	else if (_FIRE) GO_set_sprite(id,dl_sprites[|1]); // Fire
	else            GO_set_sprite(id,dl_sprites[|0]); // Default(Beam)


	if (_FIRE && g.counter1&$4) yScale = -1;
	else                        yScale =  1;

	if(!_FIRE && g.counter1&$2) 
	{
	     if (rm_pal_qual_lit()) palidx_base  = global.PI_MOB_BLU;
	     else                   palidx_base  = global.PI_PC1;
	}
	else                        palidx_base  = palidx_def;  // PI_MOB1: orange

	     if (rm_pal_qual_lit()) palidx_base += p.PI_LIT1;
	else if(!_FIRE)             palidx_base += p.PI_DRK1;

	palidx = palidx_base;
	//palidx = get_pi(palidx_base,palidx_permut);
	if (_BEAM && tw_xmas()) { GO_set_sprite(id, spr_xmas_snowball); palidx = 0; } // 12-17 audit #10: LINK's beam is the snowball too (as-drawn colours, same 8x16 origin 4,8)
	// 12-30: the snowball is painted on rows 5-10 of its 8x16 cell, the beam on rows 10-13 (its puff on 8-15).
	// Drawn in the beam's place it flew 4 pixels above the beam's line, standing and crouched. Only the
	// picture moves down; where it starts and what it hits stay the beam's. Not while it bursts (state_EXPLODE):
	// the puff is the beam's own and sits right already.
	if (_BEAM && state == state_NORMAL && tw_xmas()) draw_yoff = 4;
	else                                             draw_yoff = 0;

	update_draw_xy();







}
