/// @description  enemy_collide_pc_body()
function enemy_collide_pc_body() {


	// E2EF
	if (variable_instance_exists(id, "tw_present") && tw_present > 0) exit; // 12-17 audit #2: a wrapped enemy cannot hurt before the box opens
	if(!global.pc.iframes_timer) PC_take_damage(id);







}
