/// @description  GameOverScreen_Create()
function GameOverScreen_Create() {


	GANON_SPR = spr_Game_Over_Screen;

	x = viewXC() - (sprite_get_width( GANON_SPR)>>1);  // centered
	y = viewYB() -  sprite_get_height(GANON_SPR);      // bottom aligned


	timer = $F2; // $0501


	TEXT_LINE1 =    "GAME  OVER";
	TEXT_LINE2 = "RETURN OF GANON";
	// DEATH JOKES (12-09, owner): 2 in 3 game overs swap the second line for a gag. Off = the original.
	if (variable_global_exists("tw_death_jokes") && global.tw_death_jokes
	&& (irandom(2) != 0 || (variable_global_exists("tw_death_joke_force") && global.tw_death_joke_force))) // force: selftest "show" (12-16)
	{   TEXT_LINE2 = tw_death_joke_line();  }

	// 12-24 GRAVEYARD (board C2, owner's pick 1): one cross per death, a statue per hundred, the count in gold in line two
	YARD_on   = global.go_yard;
	YARD_n    = max(0, floor(f.death_count));
	YARD_last = go_yard_last(YARD_n);       // the count the last Ganon screen of this save showed, -1 = not known
	YARD_new  = (YARD_last < 0) ? min(3, YARD_n) : YARD_n - YARD_last;
	if (YARD_on && global.tw_death_jokes) TEXT_LINE2 = go_line_pick(YARD_n, YARD_last);
	global.go_last = { save : f.file_num, n : YARD_n, t : current_time };

	LINE1_X = viewXC() - ((string_length(TEXT_LINE1)<<3)>>1);
	LINE2_X = viewXC() - ((go_line_cells(TEXT_LINE2, YARD_n)<<3)>>1);
	LINE1_Y =       y + ($A<<3);
	LINE2_Y = LINE1_Y + ($3<<3);
	/* OG
	TEXT_LINE1 =    "GAME  OVER";
	TEXT_LINE2 = "RETURN OF GANON ";

	LINE1_X = viewXC() - ((string_length(TEXT_LINE1)>>1)<<3);
	LINE2_X = viewXC() - ((string_length(TEXT_LINE2)>>1)<<3);
	LINE1_Y =       y + ($A<<3);
	LINE2_Y = LINE1_Y + ($3<<3);
	*/

	// p.Room_Start() changes PI_MOB_RED pal to CI_BLK1_+CI_WHT1_+CI_RED3_+CI_BLK1_
	// I'm not sure why it doesn't work changing the palette here.
	TEXT_PI = global.PI_MOB_RED;


	aud_play_sound(get_audio_theme_track(dk_GannonLaugh));


	f.xp = round(f.xp*g.mod_Gameover_XP_PENALTY);
	f.xp = clamp(f.xp, 0,XP_MAX);


	// ROCKET LEAGUE (round 11): chat gets the last word on the game over screen, but only when
	// chat actually did this -- same 90 s "who last hurt you" test the death-screen assists
	// plate uses, so a run that ended on its own merits dies in dignified silence.
	if (variable_global_exists("tw_rl") && global.tw_rl
	&&  variable_global_exists("tw_last_hurter") && global.tw_last_hurter != ""
	&&  current_time - global.tw_last_hurter_t < 90000)
	{   tw_toast_push(tw_pick(["GG", "EZ", "WELL PLAYED.", "THAT WAS FUN!", "REMATCH!", "ONE. MORE. GAME.", "WHAT A GAME!", "NICE MOVES.", "EVERYBODY DANCE!"]), "", "chat", "game");  } // game callout: GAME TOASTS setting
	if (variable_global_exists("tw_last_hurter")) global.tw_last_hurter = ""; // credit spent (DeathScreen_Step leaves it for this screen)







}


/// @description  go_yard_last(count) -- the count at the last Ganon screen of this save, this session. -1 = not known
function go_yard_last(_n) {
	if (!is_struct(global.go_last) || global.go_last.save != f.file_num || global.go_last.n > _n) return -1;
	return global.go_last.n;
}


/// @description  go_line_cells(line, count) -- width of line two in letters: "{N}" is the gold count, three letters a
/// digit (two from 1000 up)
function go_line_cells(_line, _n) {
	var _c = string_length(_line);
	if (string_pos("{N}", _line) > 0) _c += string_length(string(_n)) * (_n > 999 ? 2 : 3) - 3;
	return _c;
}


/// @description  go_line_pick(count, last count or -1) -- what Ganon says (board C). Never the same line twice in eight.
function go_line_pick(_n, _last) {
	var _prev = (_last < 0) ? max(0, _n - 3) : _last, _pool = [], _i;
	// a round number was reached or passed since the last Ganon screen: always its line
	var _marks = [[1000, "{N}. I HAVE NO JOKE LEFT."], [500, "{N}. I NEED A SECOND BOOK."], [100, "{N}. I BUILT YOU A STATUE."],
	              [50, "{N}. HALFWAY TO A STATUE."], [25, "{N}. A QUARTER OF A STATUE."], [20, "{N}. NOW I AM OUT OF TOES."], [10, "{N}. I RAN OUT OF FINGERS."]];
	for (_i = 0; _i < array_length(_marks); _i++) if (_n >= _marks[_i][0] && _prev < _marks[_i][0]) return _marks[_i][1];
	if ((_n div 100) > (_prev div 100)) return "{N}. HAVE ANOTHER.";
	// chat killed him: the chatter's career, by kills this session (same 90 s test as the KILLED BY plate)
	if (variable_global_exists("tw_last_hurter") && global.tw_last_hurter != "" && current_time - global.tw_last_hurter_t < 90000)
	{
		var _k = (variable_global_exists("tw_kills") && ds_exists(global.tw_kills, ds_type_map)) ? global.tw_kills[? string_lower(string(global.tw_last_hurter))] : undefined;
		if (is_undefined(_k)) _k = 1;
		if (_k <= 1)      _pool = ["{N}. {A} IS HIRED.", "{N}. {A} DID MY JOB."];
		else if (_k == 2) _pool = ["{N}. {A} GETS A RAISE.", "{N}. {A} AGAIN."];
		else if (_k <= 4) _pool = ["{N}. PROMOTE {A}.", "{N}. I LIKE {A}."];
		else              _pool = ["{N}. ALL HAIL {A}.", "{N}. {A}, TAKE MY JOB."];
		array_push(_pool, "{N}. THANKS, {A}.");
		var _who = string_copy(string_upper(string(global.tw_last_hurter)), 1, 12);
		for (_i = 0; _i < array_length(_pool); _i++) _pool[_i] = string_replace(_pool[_i], "{A}", _who);
		return go_line_fresh(_pool, _n);
	}
	// lucky numbers, only when the count is exactly that
	switch (_n)
	{
		case 13:  return "{N}. UNLUCKY. FOR YOU.";
		case 69:  return choose("{N}. NICE.", "{N}. NO. I WILL NOT SAY IT.");
		case 255: return "{N}. ONE MORE. I OVERFLOW.";
		case 256: return "{N}. A NES WOULD SAY ZERO.";
		case 404: return "{N}. HERO NOT FOUND.";
		case 666: return "{N}. MY LUCKY NUMBER.";
	}
	if (_n > 10 && string_count(string_char_at(string(_n), 1), string(_n)) == string_length(string(_n))) return "{N}. ALL THE SAME TO ME.";
	if (_n > 0 && _n mod 10 == 0) return "{N}. I WIN THE POOL.";
	// dead again within two minutes
	if (_last >= 0 && current_time - global.go_last.t < 120000)
	{
		return go_line_fresh(["{N}. I WAS STILL LAUGHING.", "{N}. THAT TOOK " + string(max(1, (current_time - global.go_last.t) div 1000)) + " SECONDS.", "{N}? I JUST SAT DOWN.",
		                      "{N}. " + string(_last) + " IS STILL WARM.", "{N}. A RECORD. WRONG KIND.", "{N}. YOU AGAIN. ALREADY."], _n);
	}
	if (_last < 0 && _n <= 6) return go_line_fresh(["{N}. I WILL KEEP COUNT.", "{N} ALREADY. THIS WILL BE FUN.", "{N}. OH GOOD, A REGULAR.", "{N}. I BROUGHT A BIG BOOK."], _n);
	if (irandom(2) == 0) return "RETURN OF GANON {N}"; // as before: one in three is the classic
	_pool = [
		"{N}. I ONLY NEEDED ONE.", "{N}. I AM STILL COUNTING.", "{N}. MY THROAT HURTS.", "{N}. YOU SPOIL ME.", "{N}. TAKE YOUR TIME. I DO.",
		"{N}. SAME TIME TOMORROW?", "{N}. I NEVER UNPACK.", "{N}. SHIELD GOES IN FRONT.", "{N}. NOT A HIGH SCORE.", "{N}. IT IS A VERY BIG BOOK.",
		"{N}. I DO WRITE THEM DOWN.", "{N}. I NAMED THEM ALL LINK.", "{N}. DO GO ON.", "{N}. I ALMOST FELT BAD.", "{N}. I DID NOTHING. AGAIN.",
		"{N}. LOVELY. NEXT.", "{N}. NOBODY SAW. ONLY CHAT.", "{N}. I SAW WORSE. ONCE.", "{N}. WE MUST STOP MEETING.", "{N}. NOT THE CONTROLLER.",
		"{N}. EVEN BAGU IS WORRIED.", "{N}. MY BET WAS " + string((_n div 10 + 1) * 10) + ".",
		"{N} DEATHS. 0 LINES READ.", "{N}. LANE SKIPPED THIS TOO.", "{N}. CHAT, READ IT TO LANE.", "{N}. BIG DIGITS, FOR LANE.", "{N}. THE REST IS FOR CHAT.",
		"CHAT: TYPE 1 IF LANE READ THIS",
		"{N}. SKILL ISSUE", "{N}. GIT GUD", "{N}. WASTED", "{N}. FATALITY", "{N}. SHAO KAHN WINS", "{N}. CHAT DID THIS", "{N}. IT WAS THE CONTROLLER",
		"{N}. HAVE YOU TRIED JUMPING", "{N}. GANON SENDS HIS REGARDS", "{N}. I AM ERROR. YOU ARE DEAD.", "{N}. INSERT COIN TO CONTINUE",
		"{N}. LANE WILL NOT READ THIS", "{N}. LANE NEVER READS THESE", "{N}. RETURN OF GANON, AGAIN",
		"YOUR PRINCESS IS STILL ASLEEP", "READ THE SIGNS NEXT TIME, LANE", "THE CHICKEN WOULD HAVE LIVED"
	];
	if (_last >= 0 && _n > _last) array_push(_pool, "{N}. THAT IS " + string(_n - _last) + " MORE.");
	if (tw_xmas())
	{
		array_push(_pool, "{N}. THE HAT STAYS ON.", "{N}. DON'T MENTION THE HAT.", "{N}. I GOT YOU A PLOT.", "{N} GIFTS. ALL FOR ME?", "{N}. HO. HO. HO.",
		                  "{N}. I CHECKED IT TWICE.", "{N}. COAL FOR YOU. AGAIN.", "{N}. JUST WHAT I WANTED.");
		if (current_month == 1) array_push(_pool, "{N}. NEW YEAR. SAME LINK.");
	}
	if (variable_global_exists("tw_vs_mode") && global.tw_vs_mode)
		array_push(_pool, "{N}. CHAT IS WINNING.", "{N}. CHAT WORKS. I LAUGH.", "{N}. CHAT, YOU ARE HIRED.", "{N}. I SHOULD PAY CHAT.");
	return go_line_fresh(_pool, _n);
}


/// @description  go_line_fresh(lines, count) -- one of them that fits (33 letters wide) and was not among the last eight
function go_line_fresh(_pool, _n) {
	var _ok = [], _fit = [];
	for (var _i = 0; _i < array_length(_pool); _i++)
	{
		if (go_line_cells(_pool[_i], _n) > 33) continue;
		array_push(_fit, _pool[_i]);
		var _seen = false;
		for (var _j = 0; _j < array_length(global.go_recent); _j++) if (global.go_recent[_j] == _pool[_i]) _seen = true;
		if (!_seen) array_push(_ok, _pool[_i]);
	}
	if (array_length(_ok) == 0) _ok = _fit;
	if (array_length(_ok) == 0) return "RETURN OF GANON";
	var _l = _ok[irandom(array_length(_ok) - 1)];
	array_push(global.go_recent, _l);
	if (array_length(global.go_recent) > 8) array_delete(global.go_recent, 0, 1);
	return _l;
}


/// @description  go_yard_cells(statues) -- every free place for a cross as [x, y], top left on a 480x270 screen, in the
/// order they fill: front row first, from Ganon outward, left and right in turn. Statues 5 to 9 take places at the back.
function go_yard_cells(_st) {
	var _out = [], _bl = max(0, ((min(_st, 9) - 1) div 2) - 1), _br = max(0, (min(_st, 9) div 2) - 2);
	for (var _r = 0; _r < 6; _r++)
	{
		var _fl = 10 - (_r > 3 ? 2 * _bl : 0), _fr = 10 - (_r > 3 ? 2 * _br : 0), _sh = (_r & 1) ? 6 : 0;
		for (var _k = 0; _k < 10; _k++)
		{
			if (_k < _fl) array_push(_out, [144 - _sh - 12 * _k, 242 - 15 * _r]);
			if (_k < _fr) array_push(_out, [328 + _sh + 12 * _k, 242 - 15 * _r]);
		}
	}
	return _out;
}


/// @description  go_yard_rise(frame, i, new) -- rows (0..12) that show of new cross number i of `new`, `frame` frames in
function go_yard_rise(_frame, _i, _new) {
	if (!global.go_yard_rise) return 12;
	var _gap = (_new <= 3) ? 18 : 2 * (18 div (_new - 1));
	return clamp((_frame - _i * _gap) div 2, 0, 12);
}

