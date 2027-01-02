/// @description  aud_toggle_mus()
function aud_toggle_mus() {


	if ( audio_group_get_gain(audiogroup_mus)>0) // the group is what gets muted; >0 b/c it can be .5 and below
	{    audio_group_set_gain(audiogroup_mus,                0, 0);  } //    mute
	else audio_group_set_gain(audiogroup_mus, Audio.mus_vol/10, 0);    // un-mute







}
