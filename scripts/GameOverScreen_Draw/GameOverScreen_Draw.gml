/// @description  GameOverScreen_Draw()
function GameOverScreen_Draw() {


	set_background_color(p.GameOverScreen_BGR_COLOR);

	if (timer>2)
	{
	    draw_sprite_(GANON_SPR,0, x,y, global.PI_MOB_ORG);
	    if (tw_xmas()) draw_sprite_(spr_xmas_hat_sil,0, x+128,y+147, 0, 2,2); // 12-16 XMAS, owner: "a blacked-out one like his shadow" -- silhouette hat with his orange outline, brim on the head top (123-132,143)
	    if (YARD_on) go_yard_draw(x - 112, y - 46, YARD_n, YARD_new, $F2 - timer);
	}



	draw_text_(LINE1_X, LINE1_Y, TEXT_LINE1, -1, TEXT_PI);
	var _np = string_pos("{N}", TEXT_LINE2);
	if (_np == 0) draw_text_(LINE2_X, LINE2_Y, TEXT_LINE2, -1, TEXT_PI);
	else
	{   // the words before the count, the count in gold, the words after it
		var _dig = string(YARD_n), _k = (YARD_n > 999) ? 2 : 3, _dx = LINE2_X + ((_np - 1) << 3);
		if (_np > 1) draw_text_(LINE2_X, LINE2_Y, string_copy(TEXT_LINE2, 1, _np - 1), -1, TEXT_PI);
		var _rest = string_delete(TEXT_LINE2, 1, _np + 2);
		if (_rest != "") draw_text_(_dx + string_length(_dig) * 8 * _k, LINE2_Y, _rest, -1, TEXT_PI);
		var _tf = gpu_get_tex_filter(); gpu_set_tex_filter(false);
		for (var _p = 0; _p < 2; _p++) for (var _i = 1; _i <= string_length(_dig); _i++) // black edge first, then gold
			draw_sprite_part_ext(spr_Yard_digits, 0, real(string_char_at(_dig, _i)) * 8, 0, 8, 8, _dx + (_i - 1) * 8 * _k + 1 - _p, LINE2_Y + 7 - 6 * _k + 1 - _p, _k, _k,
			                     (_p == 0) ? c_black : make_colour_rgb(248, 184, 0), 1);
		gpu_set_tex_filter(_tf);
	}







}


/// @description  go_yard_draw(x, y, deaths, new deaths, frame) -- crosses = deaths mod 100, a statue per full hundred.
/// New crosses rise out of the ground one after the other; a statue is white on the screen it is built on.
function go_yard_draw(_ox, _oy, _n, _new, _frame) {
	static _at = [[4,219], [458,219], [4,159], [458,159], [28,159], [434,159], [52,159], [410,159], [76,159]];
	var _st = min(9, _n div 100), _cr = _n mod 100, _cells = go_yard_cells(_st), _first = max(0, _cr - _new), _i;
	for (_i = 0; _i < _st; _i++)
		draw_sprite_ext(((_i + 1) * 100 > _n - _new && _n < 1000) ? spr_Yard_statue_new : spr_Yard_statue, 0, _ox + _at[_i][0], _oy + _at[_i][1], 1, 1, 0, c_white, 1);
	for (_i = 0; _i < min(_cr, array_length(_cells)); _i++)
	{
		var _h = (_i < _first) ? 12 : go_yard_rise(_frame, _i - _first, _cr - _first);
		if (_h > 0) draw_sprite_part(spr_Yard_cross, 0, 0, 0, 8, _h, _ox + _cells[_i][0], _oy + _cells[_i][1] + 12 - _h);
	}
}

