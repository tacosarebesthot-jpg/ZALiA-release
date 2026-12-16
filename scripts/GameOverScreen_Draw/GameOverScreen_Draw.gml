/// @description  GameOverScreen_Draw()
function GameOverScreen_Draw() {


	set_background_color(p.GameOverScreen_BGR_COLOR);

	if (timer>2)
	{
	    draw_sprite_(GANON_SPR,0, x,y, global.PI_MOB_ORG);
	    if (tw_xmas()) draw_sprite_(spr_xmas_hat_sil,0, x+128,y+147, 0, 2,2); // 12-16 XMAS, owner: "a blacked-out one like his shadow" -- silhouette hat with his orange outline, brim on the head top (123-132,143)
	}



	draw_text_(LINE1_X, LINE1_Y, TEXT_LINE1, -1, TEXT_PI);
	draw_text_(LINE2_X, LINE2_Y, TEXT_LINE2, -1, TEXT_PI);







}
