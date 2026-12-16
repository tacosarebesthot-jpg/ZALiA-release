function init_SwordBeam() {

	GO_sprite_init(spr_Enemy_Sword_beam);
	GO_init_palidx(global.PI_MOB_RED);
	if (tw_xmas()) { GO_sprite_init(spr_xmas_snowball); GO_init_palidx(0); } // 12-16 XMAS: every sword beam is a snowball (as-drawn colours)

	vspd_adj = 2;




}
