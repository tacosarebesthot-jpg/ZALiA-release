/// @description  PC_take_damage(obj inst Enemy, *alt damage)
/// @param obj inst Enemy
/// @param  *alt damage
function PC_take_damage() {


	if (g.cheat_invuln)
	{
	    exit; // CHEAT: invincibility — take no damage
	}

	if (global.pc.iframes_timer)
	{
	    exit; // !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
	}

	// PORT (10-24 VOD 2:47:03, Lane: "so I didn't get to level up from that?"): the crystal
	// cutscene (CrystalHolder counter 2..4: rise, fanfare, HP/MP refill) locks Link in place and
	// only awards the level-up XP at its end, while the crystal bit was set at its start. Stock
	// Zelda II has nothing alive in a boss room then; chat !swarm mobs are, and one killed him
	// mid-cutscene -> crystal counted, XP gone, 25% XP game-over penalty on top. Link cannot be
	// hurt while the sequence runs.
	// (the object asset is CrHoA; "CrystalHolder" is only the data-table name)
	if (instance_exists(CrHoA))
	{
		var _cs = false;
		with (CrHoA) { if (variable_instance_exists(id, "counter") && counter >= 2) _cs = true; }
		if (_cs) exit;
	}

	if (global.pc.HoldItem_timer)
	{
	    exit; // invincible while holding item overhead
	}

	// FLAWLESS tracker (B65): any real PC hit while a boss is alive dirties the
	// fight -- twitch_tick only throws the finisher toast if this never got set.
	if (variable_global_exists("tw_boss_seen") && global.tw_boss_seen)
	{   global.tw_boss_damaged = true;  tw_kahn_heckle("hit");  } // KAHN HECKLES (12-09): sparse, see tw_kahn_heckle
	// announcer pack (10-14): a hit while a chat swarm is up forfeits the EXCELLENT call
	if (variable_global_exists("tw_swarm_armed") && global.tw_swarm_armed)
	{   global.tw_swarm_hit = true;  }


	var _INST = argument[0];

	var                   _ALT_DMG = undefined;
	if (argument_count>1) _ALT_DMG = argument[1];

	if(!_INST 
	&&  is_undefined(_ALT_DMG) )
	{
	    exit; // !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
	}




	// ---------------------------------------------------------------
	// E2EF & E45C
	if (_INST)
	{
	    f.xpDrain = g.dl_XP_DRAIN[|_INST.xp_drain];
	}



	// ---------------------------------------------------------------
	// E314
	var _damage = 0;

	if(!is_undefined(_ALT_DMG))
	{
	    _damage = _ALT_DMG;
	}
	else if (_INST)
	{
	    var _DAMAGE = g.dg_enemy_damage[#f.level_lif-1, _INST.attack_level];
	        _damage = _DAMAGE;
	    if (_damage)
	    {
	        switch(sign(g.spells_active&SPL_PRTC) + sign(f.items&ITM_RING)){
	        default:{_damage=_DAMAGE; break;}
	        case  1:{_damage=_DAMAGE>>1; break;}
	        case  2:{_damage=round(_DAMAGE*.33); break;} // changed 7/28/23
	        }
        
	        _damage = max(1,_damage); // Added 7/28/23. I believe every dmg in OG is at least 1.
	    }
	}

	// !dmgup (Z3 port, round 10b): chat doubled incoming damage for a while. Applied
	// after the ring/shield reduction so the effect is exactly "twice what you'd take".
	if (_damage > 0 && variable_global_exists("tw_dmg_mult") && global.tw_dmg_mult > 1)
	{   _damage = _damage * global.tw_dmg_mult;  }


	if (_damage > 0 && tw_nemesis_is(_INST)) _damage = ceil(_damage * 1.5); // NEMESIS (12-25) hits harder


	if (g.DevTools_state)
	{   // g.dev_invState. 2: skip all, 1 skip dmg, 0 regular
	    if (g.dev_invState&$3==2)  exit; // !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
	    if (g.dev_invState&$3==1) _damage = 0; // dev
	}

	tw_hit_note(_INST); // NEMESIS: who it was, in case this is the last hit
	adjust_stat(-_damage, 0);



	// ---------------------------------------------------------------
	with(global.pc)
	{
	    attack_phase  = 0;
	    iframes_timer = 4;
    
	    stun_timer = Stun_DURATION1; // $20
    
	    if (is_cucco 
	    &&  CUCCO_KNOCKBACK_REDUCTION )
	    {
	        stun_timer = Stun_DURATION2; // $1A
	    }
	    /*
	    if (Cucco_STUNNED_BEHAVIOR 
	    &&  isVal(cucco_knockback_testing,2,3,4) 
	    &&  pc_is_cucco() )
	    {
	        stun_timer = Stun_DURATION2;
	    }
	    */
    
	    if (f.hp<=0) is_dead = true;
    
    
    
	    // Knockback --------------------------------------
	    if (_INST)
	    {
	        var _AMOUNT=$D;
        
	        if (is_cucco 
	        &&  CUCCO_KNOCKBACK_REDUCTION )
	        {
	            _AMOUNT=$C;
	        }
	        /*
	        if (Cucco_STUNNED_BEHAVIOR 
	        &&  isVal(cucco_knockback_testing,1,3,4) 
	        &&  is_cucco )
	        {
	            _AMOUNT=$C;
	        }
	        */
	        pushback_pc(_INST.x, _AMOUNT);
	        // ROCKET LEAGUE: BUMPING! rides the knockback from a real enemy hit. 3 s throttle --
	        // a mob you are stuck inside re-hits every few iframes and would spam the drawer.
	        // Skipped when this hit is also a one-container survival: WHAT A SAVE wins (below).
	        if (variable_global_exists("tw_rl") && global.tw_rl && f.hp > Container_AMT && current_time - global.tw_rl_bump_t > 3000)
	        {   global.tw_rl_bump_t = current_time; tw_toast_push(tw_pick_main(["BUMPING!", "NICE BUMP!", "INCOMING!"]), "", "chat", "game");  } // game callout: GAME TOASTS setting
	    }
	    else
	    {
	        if (( xScale && !(cs&$2)) 
	        ||  (!xScale && !(cs&$1)) )
	        {
	            hspd = ($A * -xScale) &$FF;
	        }
	    }
    
    
	    if(!HoldItem_timer  // MOD
	    &&  g.gui_state==g.gui_state_NONE ) // Added 2024/07/24. PC can't jump after taking damage with dialogue window open. It causes a scenario where PC_update_vertical() can't update vspd because: cs&$4=$4, ogr=0, vspd=$FE.
	    {
	        if(!is_fairy)
	        {
	            cs  &= ~CS_BTM;     // removes CS_BTM
	            vspd = VSPD_DAMAGE; // VSPD_DAMAGE: $FE. Low velocity
	            /*
	            if (Cucco_STUNNED_BEHAVIOR 
	            &&  isVal(cucco_knockback_testing,1,3) 
	            &&  is_cucco )
	            {
	                vspd = VSPD_DAMAGE2; // $FF
	                vspd_grav = 0;
	            }
	            */
	        }
	    }
    
    
	    // Cucco Fury --------------------------------------
	    if (g.mod_PC_CUCCO_3 
	    &&  is_cucco 
	    &&  _damage )
	    {
	        Cucco_damaged_count++;
	        Cucco_damage_taken += _damage;
        
        
	        var _HP_MAX = get_stat_max(STR_Heart);
        
	        if (_damage           >=round(_HP_MAX*0.5)  // If this hit is hard enough.
	        ||  Cucco_damage_taken>=round(_HP_MAX*0.7)  // If total dmg taken is enough
	        || (Cucco_damage_taken>=round(_HP_MAX*0.15) && Cucco_damaged_count>=$20)  // If hit enough times
	        || (Cucco_damage_taken>=round(_HP_MAX*0.4)  && Cucco_damaged_count>=$03) )
	        {
	            Cucco_rage_tokens++; // Triggers fury atk when ready.
            
	            Cucco_damaged_count = 0;
	            Cucco_damage_taken  = 0;
	        }
	    }
	}



	aud_play_sound(get_audio_theme_track(STR_PC+STR_Damage));


	// ROCKET LEAGUE: WHAT A SAVE! -- survived the hit with one heart container or less left
	// (Container_AMT = $20 of hp per container). 5 s throttle so a long chip-damage fight at
	// low health doesn't turn into a wall of plates.
	if (variable_global_exists("tw_rl") && global.tw_rl && f.hp > 0 && f.hp <= Container_AMT && current_time - global.tw_rl_save_t > 5000)
	{   global.tw_rl_save_t = current_time; tw_toast_push(tw_pick_main(["WHAT A SAVE!", "CLOSE ONE!", "HOLY COW!"]), "", "win");  }







}
