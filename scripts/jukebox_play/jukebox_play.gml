/// @description  jukebox_play()
// ============================================================================
// NES-MUSIC JUKEBOX: play the currently-selected track, looping, through the
// game's existing music path (aud_play_sound). That routine stops all
// audiogroup_mus sounds first, plays on audiogroup_mus, and the audiogroup_mus
// master gain (Audio.mus_vol/10, set in Audio_Create) is what enforces the
// user's music volume -- so playback here automatically respects mus_vol.
//
// We pass loop=true and a JUKEBOX theme string so the normal area-music
// state machine (Audio_update_2) does NOT treat this as a room track and
// fight us for the channel.
//
// Play-safe + fully guarded. Reversible (delete script + yyp/.yy entry).
// ============================================================================
function jukebox_play() {

	// guard: model must be initialised
	if (!variable_global_exists("jukebox_assets")) return;
	if (!variable_global_exists("jukebox_idx"))    return;
	if (!variable_global_exists("jukebox_count"))  return;

	// clamp/wrap index defensively
	var _n = global.jukebox_count;
	if (_n <= 0) return;
	var _i = global.jukebox_idx;
	_i = ((_i mod _n) + _n) mod _n; // safe wrap for negatives too
	global.jukebox_idx = _i;

	var _asset = global.jukebox_assets[_i];
	if (_asset == -1) // asset wasn't imported -- bail quietly, keep whatever is playing
	{
	    if (variable_global_exists("jukebox_msg"))
	    {
	        global.jukebox_msg       = "TRACK MISSING #" + string(_i + 1);
	        global.jukebox_msg_timer = 120;
	    }
	    return;
	}

	// stop our previous jukebox instance explicitly (aud_play_sound also stops
	// the whole music group, but this keeps our own bookkeeping clean).
	if (variable_global_exists("jukebox_inst")
	&&  global.jukebox_inst
	&&  audio_exists(global.jukebox_inst)
	&&  audio_is_playing(global.jukebox_inst))
	{
	    audio_stop_sound(global.jukebox_inst);
	}

	// play looping via the existing music system. Signature:
	//   aud_play_sound(sound, *priority, *loop, *volume, *theme)
	// theme "JUKEBOX" is a sentinel so the room-music logic leaves it alone.
	// PLAY MODE (2026-07-27): only JB_REPEAT loops the instance. ADVANCE and SHUFFLE
	// need the track to actually END so the poll in Surface_Draw_GUI_End can see it
	// stop and pick the next one.
	var _mode = variable_global_exists("jukebox_mode") ? global.jukebox_mode : JB_ADVANCE;
	var _loop = (_mode == JB_REPEAT);

	var _inst = 0;

	// EXTERNAL playlist tracks are runtime streams (audio_create_stream), which belong
	// to NO audiogroup. aud_play_sound() branches on audiogroup membership, so it would
	// treat these as SFX: it would skip the audiogroup_mus stop AND the audiogroup_mus
	// master gain would never apply, leaving the player's music volume slider dead.
	// So play them directly and apply Audio.mus_vol by hand, matching what the master
	// gain does for asset tracks (Audio_Create sets it to mus_vol/10).
	if (variable_global_exists("jukebox_playlist")
	&&  global.jukebox_playlist == JukeboxPL.EXTERNAL)
	{
	    audio_group_stop_all(audiogroup_mus); // silence area music ourselves
	    if (instance_exists(Audio)) Audio.mus_rm_inst = 0;

	    _inst = audio_play_sound(_asset, 100, _loop);
	    if (_inst && instance_exists(Audio))
	    {
	        audio_sound_gain(_inst, Audio.mus_vol / 10, 0);
	    }
	}
	else if (instance_exists(Audio) && !sound_is_audio_group(_asset, audiogroup_mus))
	{
	    // 12-18 (owner: "!music overlaps what is already playing, 2 songs"): tracks that never went
	    // through add_sound_data (mus_NESJUKE_*, the MK / Mega Man imports...) have no STR_AudioGroup,
	    // so aud_play_sound took them for SFX: the room music was never stopped and both played.
	    // Do the music branch by hand: stop the group, play, own the room-music instance.
	    audio_group_stop_all(audiogroup_mus);
	    _inst = audio_play_sound(_asset, 100, _loop);
	    Audio.mus_rm_inst = _inst;
	    tw_nowplaying_set(_asset, 0);
	}
	else if (instance_exists(Audio))
	{
	    _inst = aud_play_sound(_asset, -1, _loop, -1, "JUKEBOX");
	}

	global.jukebox_inst = _inst;

	// TELL THE COMPANION WINDOW what is actually playing. Without this the Jukebox
	// window only knows about tracks IT asked for -- press next in game, or let
	// auto-advance move on, and its highlight goes stale. One tiny file, written
	// only on a track change, so it costs nothing per frame.
	var _nf = file_text_open_write("jukebox_now.txt");
	if (_nf != -1)
	{
	    file_text_write_string(_nf, string(_i));
	    file_text_close(_nf);
	}

	if (DEV) show_debug_message("[JUKEBOX] play #" + string(_i + 1) + " (" + audio_get_name(_asset) + ") inst=" + string(_inst));

}


/// @description  jukebox_skip_room_song(dir) -- PAGE DOWN / PAGE UP with the jukebox OFF: another song for the room he is in,
/// from the same theme's own songs (owner 12-25: "skip the song on the screen", not the jukebox list). Same steps as Audio_Room_Start.
function jukebox_skip_room_song(_dir) {
	if (!instance_exists(Audio)) return false;
	with (Audio)
	{
		var _list = [], _theme = string(rm_music_theme), _xk = "XMAS" + _theme, _xmas = false;
		if (variable_global_exists("dl_Xmas_MUSIC") && ds_exists(global.dl_Xmas_MUSIC, ds_type_list) && ds_list_find_index(global.dl_Xmas_MUSIC, mus_rm_body) != -1)
		{
			_xmas = true;
			for (var _i = 0; _i < ds_list_size(global.dl_Xmas_MUSIC); _i++) array_push(_list, global.dl_Xmas_MUSIC[| _i]);
		}
		else
		{
			var _n = val(dm[? _theme + STR_Track + STR_Count]);
			for (var _i = 1; _i <= _n; _i++)
			{
				var _s = dm[? _theme + STR_Track + hex_str(_i) + STR_Body];
				if (is_undefined(_s) || !audio_exists(_s)) continue;
				var _have = false; for (var _j = 0; _j < array_length(_list); _j++) if (_list[_j] == _s) _have = true;
				if (!_have) array_push(_list, _s);
			}
		}
		var _c = array_length(_list);
		if (_c < 2) { global.jukebox_msg = "ONLY ONE SONG HERE"; global.jukebox_msg_timer = 90; return false; }
		var _at = -1; for (var _i = 0; _i < _c; _i++) if (_list[_i] == mus_rm_body) _at = _i;
		_at = (_at < 0) ? 0 : (_at + _dir + _c) mod _c;
		mus_rm_body = _list[_at];
		if (_xmas) dm[? _xk] = mus_rm_body;
		mus_rm_intr = 0; can_play_mus_rm_body = true;
		ds_map_clear(dm_music_inst);
		audio_group_stop_all(audiogroup_mus);
		mus_rm_inst = aud_play_sound(snd_0);
		mus_rm_pos_prev = 0; mus_rm_pos_curr = 0; mus_rm_body_last_pos = 0;
		global.jukebox_msg = "SONG " + string(_at + 1) + "/" + string(_c); global.jukebox_msg_timer = 120;
	}
	return true;
}
