/// @description  get_audio_theme_track_random(theme)
/// @param theme
function get_audio_theme_track_random() {


	with(Audio)
	{
	    var _THEME = argument[0];
    
	    var _track       = val(dm[?_THEME+STR_Default]);
	    var _TRACK_COUNT = val(dm[?_THEME+STR_Track+STR_Count]);
	    //sdm("_TRACK_COUNT "+string(_TRACK_COUNT));
    
    
	    if (_TRACK_COUNT>1)
	    {
	        var _i, _sound;
	        var _dl_SOUNDS = ds_list_create();
	        /* 2027-01-01 MUSIC ORDER: FRESH = every qualifying song goes in the list, the rare ones are noted
	           for the bag (tw_music_pick). Sound-effect themes and SAME stay on the shared dice as before. */
	        var _fresh = tw_music_on() && val(dm[?_THEME+STR_Track+STR_Count+STR_Music])>0;
	        var _rare = [];
        
	        switch(audio_set)
	        {
	            // ---------------------------------------------------------------
	            default:{
	            for(_i=1; _i<=_TRACK_COUNT; _i++)
	            {
	                _sound = dm[?_THEME+STR_Track+hex_str(_i)+STR_Body];
	                if(!is_undefined(_sound))
	                {
	                    if(!val(dm[?audio_get_name(_sound)+STR_Rando+STR_Value+"02"]))
	                    {
	                        if (_fresh && val(dm[?audio_get_name(_sound)+STR_Rando+STR_Value+"01"])) array_push(_rare,_sound);
	                        if(!val(dm[?audio_get_name(_sound)+STR_Rando+STR_Value+"01"]) 
	                        || _fresh || !irandom($3) )
	                        {
	                            ds_list_add(_dl_SOUNDS,_sound);
	                        }
	                    }
	                }
	            }
	            //var _NUM = irandom(_TRACK_COUNT-1)+1;
	            //_track = val(dm[?_THEME+STR_Track+hex_str(_NUM)+STR_Body], _track);
	            break;}//default
            
            
            
            
	            // ---------------------------------------------------------------
	            case dk_RandomCustom:{
	            var _DK1 = STR_Unique+STR_Track;
	            var _COUNT = val(dm[?_THEME+_DK1+STR_Count+STR_Music]);
	            if (_COUNT)
	            {
	                for(_i=1; _i<=_COUNT; _i++)
	                {
	                        _sound = val(dm[?_THEME+_DK1+STR_Music+hex_str(_i)+STR_Body]);
	                    if (_sound 
	                    &&  val(dm_random_custom[?_THEME+hex_str(_i)+STR_Qualified]) ) // if it's set in the AUDIO CUSTOM audio set
	                    {
	                        if (_fresh && val(dm[?STR_Rando+STR_Value+"01"+audio_get_name(_sound)])) array_push(_rare,_sound);
	                        if(!val(dm[?STR_Rando+STR_Value+"01"+audio_get_name(_sound)]) 
	                        || _fresh || !irandom($3) )
	                        {
	                            ds_list_add(_dl_SOUNDS,_sound);
	                        }
	                    }
	                }
	            }
	            else
	            {
	                for(_i=1; _i<=_TRACK_COUNT; _i++)
	                {
	                    _sound = dm[?_THEME+_DK1+hex_str(_i)+STR_Body];
	                    if(!is_undefined(_sound))
	                    {
	                        if (_fresh && val(dm[?STR_Rando+STR_Value+"01"+audio_get_name(_sound)])) array_push(_rare,_sound);
	                        if(!val(dm[?STR_Rando+STR_Value+"01"+audio_get_name(_sound)]) 
	                        || _fresh || !irandom($3) )
	                        {
	                            ds_list_add(_dl_SOUNDS,_sound);
	                        }
	                    }
	                }
	                //var _NUM = irandom(_TRACK_COUNT-1)+1;
	                //_track = val(dm[?_THEME+_DK1+hex_str(_NUM)+STR_Body], _track);
	            }
	            break;}//case dk_RandomCustom
	        }//switch(audio_set)

	        // 12-30: a title-screen theme loops its one pick for as long as the screen is up, so a one-shot cue
	        // (MM4 Title 6 s, Castlevania2 GameStart 16 s) was the same sound over and over. Random picks skip them.
	        if (_THEME==STR_Title || _THEME==dk_FileSelect || _THEME==dk_ContinueSave)
	        {
	            for (_i=ds_list_size(_dl_SOUNDS)-1; _i>=0; _i--)
	            {
	                if (ds_list_size(_dl_SOUNDS)>1 && audio_sound_length(_dl_SOUNDS[|_i])<20) ds_list_delete(_dl_SOUNDS,_i);
	            }
	        }
        
        
        
        
	        if (ds_list_size(   _dl_SOUNDS) && _fresh)
	        {
	            var _cands = [];
	            for (_i=0; _i<ds_list_size(_dl_SOUNDS); _i++)
	            {   if (!array_contains(_cands,_dl_SOUNDS[|_i])) array_push(_cands,_dl_SOUNDS[|_i]);  }
	            _track = tw_music_pick(_THEME+"|"+audio_set, _cands, _rare);
	        }
	        else if (ds_list_size(_dl_SOUNDS))
	        {
	            ds_list_shuffle(_dl_SOUNDS);
	            _track =        _dl_SOUNDS[|0];
	        }
        
	        ds_list_destroy(_dl_SOUNDS); _dl_SOUNDS=undefined;
	    }
    
    
    
    
	    return _track;
	}


	return 0;







}

/* 2027-01-01 (owner): MUSIC ORDER: FRESH. "set up the music to be random each run so they don't play in the same order
   every time we load a game and rooms". The shared dice are seeded with 0 at every start and file load, so music gets a
   generator of its own (seeded from the clock; never randomize / random_set_seed, and nothing is taken from irandom). */

function tw_music_on() {
	return variable_global_exists("music_order_fresh") && global.music_order_fresh;
}

/// 0 .. n-1 (Park-Miller, as tw_roll does for the sleigh's presents)
function tw_music_roll(_n) {
	if (!variable_global_exists("tw_music_s") || global.tw_music_s < 1)
	{
		global.tw_music_s = 1 + ((get_timer() + current_time * 7919 + round(date_current_datetime() * 86400)) mod 2147483646);
		repeat (4) global.tw_music_s = (global.tw_music_s * 16807) mod 2147483647;
	}
	global.tw_music_s = (global.tw_music_s * 16807) mod 2147483647;
	if (_n <= 1) return 0;
	return global.tw_music_s mod _n;
}

/// One pick from a bag: every candidate plays once before any repeats, and never the last one twice in a row.
/// key = pool name. cands = what qualifies right now (it may change between picks: custom set, jukebox zones).
/// rare = candidates that get into only one bag in four. avoid = a value to pass over (the song that is on).
function tw_music_pick(_key, _cands, _rare, _avoid = undefined) {
	var _n = array_length(_cands);
	if (_n < 1) return undefined;
	if (!variable_global_exists("tw_music_bags")) global.tw_music_bags = ds_map_create();
	var _b = global.tw_music_bags[? _key];
	if (is_undefined(_b))
	{
		_b = { todo: [], known: [], last: undefined, bags: 0 };
		global.tw_music_bags[? _key] = _b;
	}
	if (!is_undefined(_avoid)) _b.last = _avoid;
	var _at = -1;
	repeat (2) // the running bag, then a new one
	{
		for (var _i = 0; _i < _n; _i++)
		{   // new to this bag: slotted in at a random place, which also shuffles a new bag
			if (array_contains(_b.known, _cands[_i])) continue;
			array_push(_b.known, _cands[_i]);
			if (array_contains(_rare, _cands[_i]) && tw_music_roll(4) != 0) continue;
			array_insert(_b.todo, tw_music_roll(array_length(_b.todo) + 1), _cands[_i]);
		}
		for (var _j = 0; _j < array_length(_b.todo); _j++)
		{   // a song that no longer qualifies stays in the bag, passed over, in case it comes back
			if (!array_contains(_cands, _b.todo[_j]) || (_n > 1 && _b.todo[_j] == _b.last)) continue;
			_at = _j;
			break;
		}
		if (_at >= 0) break;
		_b.todo  = [];
		_b.known = [];
		_b.bags++;
	}
	var _pick;
	if (_at >= 0)
	{
		_pick = _b.todo[_at];
		array_delete(_b.todo, _at, 1);
	}
	else
	{   // the new bag holds nothing but the last one (the rare ones sat out): any other
		var _other = [];
		for (var _k = 0; _k < _n; _k++) if (_n == 1 || _cands[_k] != _b.last) array_push(_other, _cands[_k]);
		_pick = _other[tw_music_roll(array_length(_other))];
	}
	_b.last = _pick;
	return _pick;
}
