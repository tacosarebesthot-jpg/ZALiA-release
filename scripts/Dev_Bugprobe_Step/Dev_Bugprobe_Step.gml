/// @description  Dev_Bugprobe_Step()
function Dev_Bugprobe_Step() {


	// ============================================================
	// DEV BUG PROBE HARNESS  (added 2026-06-22)
	//   Additive, DEV+flag gated diagnostic harness. Produces runtime evidence
	//   for several reported bugs and writes a structured text report to
	//   working_directory + "bugprobe/report.txt".
	//
	//   Trigger: DEV must be true AND working_directory + "_bugprobe.flag" must
	//   exist (mirrors the existing "_autosweep.flag" pattern in g_Create/g_Step).
	//   Runs ALONGSIDE the existing autosweep auto-pilot (boot -> file select ->
	//   load save 1) so the probes have a live game to observe; it does not
	//   replace or alter the autosweep's own behavior.
	//
	//   Called bare (no with()) from g_Step(), so self == g here, same as
	//   update_QuitAppMenu()/update_change_room() are called. room_type, f,
	//   gui_state etc. resolve through g exactly like the rest of g_Step.
	//
	//   PROBE BUG5 (wrong overworld exit) does NOT live in this switch -- its
	//   log call is inline in update_change_room_1a.gml (one line per room
	//   change, via dev_bugprobe_bug5_log()). PROBE BUG6 (OW walk stutter) DOES
	//   live here: it drives its own warp into the overworld and a virtual
	//   held-Right press, then logs ~48 per-frame samples.
	// ============================================================
	if (!(DEV && global.bugprobe)) exit; // !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!


	global.bugprobe_t++;


	// ---- shared report-file helper -----------------------------------------
	// (kept local; this is the only place that writes bugprobe/report.txt)
	// NOTE: assigned fresh each call (not "static ... = function") -- there is no
	// existing precedent for a static function-var inside a script function anywhere
	// else in this codebase, so this avoids relying on an unverified GML pattern.
	var _bp_log = function(_line) {
		directory_create(working_directory + "bugprobe");
		var _f = file_text_open_append(working_directory + "bugprobe/report.txt");
		file_text_write_string(_f, _line);
		file_text_writeln(_f);
		file_text_close(_f);
	}


	// ---- shared machine-readable verdict helper -----------------------------
	// Writes ONE grep-friendly line via the SAME _bp_log writer above (no second
	// file handle). Format: "RESULT  id=<id>  status=<PASS|FAIL|SKIP>  <detail>"
	// NOTE: anonymous function-vars in GML do NOT close over sibling local vars
	// (no lexical capture of _bp_log) -- calling _bp_log(...) as a bare identifier
	// from inside this function's body throws "variable not found" at runtime,
	// which the global exception_unhandled_handler (g_Create.gml) silently
	// swallows -- that's why no RESULT line ever reached report.txt. Fix: pass
	// the writer in explicitly as a function-value argument (a normal value
	// pass, not a scope capture) so bp_result calls the SAME writer instance.
	var bp_result = function(_log_fn, _id, _status, _detail) {
		_log_fn("RESULT  id=" + _id + "  status=" + _status + "  " + _detail);
	}


	// ------------------------------------------------------------------------
	// One-time setup: stamp the report file so re-runs are easy to tell apart.
	if (!global.bugprobe_started)
	{
		global.bugprobe_started = true;
		directory_create(working_directory + "bugprobe");
		_bp_log("BUGPROBE_START  t=" + string(global.bugprobe_t) + "  room=" + room_get_name(room));
	}


	// ------------------------------------------------------------------------
	// PROBE LAYERING + PROBE PALETTE: both need a live save loaded and the PC
	// in gameplay. Use the same room_type=="A" gate the autosweep uses, plus
	// a guard so each probe only fires ONCE (no spam every frame).
	if (g.room_type == "A"
	&&  instance_exists(f)
	&&  instance_exists(global.pc) )
	{
		// ---- PROBE PALETTE: fires once, as soon as a save is live ----------
		if (!global.bugprobe_palette_done)
		{
			global.bugprobe_palette_done = true;

			var _rando_state = "?";
			if (variable_instance_exists(g, "RandoPalette_state")) _rando_state = string(g.RandoPalette_state); // RandoPalette_state is an instance var on g, not a global

			var _save_setting = "undefined";
			if (variable_global_exists("dm_save_file_settings")
			&&  !is_undefined(global.dm_save_file_settings)
			&&  ds_exists(global.dm_save_file_settings, ds_type_map) )
			{
				var _v = global.dm_save_file_settings[?STR_Randomize+STR_Palette];
				if (!is_undefined(_v)) _save_setting = string(_v);
			}

			// Does f.dm_rando contain ANY key mentioning "_Palette"?
			var _rando_has_palette_keys = "no";
			if (instance_exists(f) && ds_exists(f.dm_rando, ds_type_map))
			{
				var _k = ds_map_find_first(f.dm_rando);
				while (!is_undefined(_k))
				{
					if (string_pos(STR_Palette, _k) > 0)
					{
						_rando_has_palette_keys = "yes (key=" + _k + ")";
						break;
					}
					_k = ds_map_find_next(f.dm_rando, _k);
				}
			}

			_bp_log("PROBE PALETTE: g.RandoPalette_state=" + _rando_state
			      + "  save_setting[" + (STR_Randomize+STR_Palette) + "]=" + _save_setting
			      + "  f.dm_rando_has_Palette_keys=" + _rando_has_palette_keys
			      + "  room=" + g.rm_name);

			// STRETCH (programmatic 2nd-file differential) intentionally SKIPPED:
			// creating/loading a second save file from inside a live probe run
			// risks clobbering the user's actual save slots (file_save/file_load
			// operate on fixed slot numbers, not sandboxed copies). The static
			// root cause is already known (g.RandoPalette_state is a GLOBAL pref
			// persisted in UserPreferences.txt, not per-save), so logging the
			// current state robustly (above) is sufficient evidence without that
			// risk. See report line "PROBE PALETTE SKIP" below.
			_bp_log("PROBE PALETTE SKIP: differential (2nd rando file) skipped -- risk of corrupting real save slots; root cause already static (UserPreferences.txt global leak)");

			// ---- PROBE PALETTE verdict ---------------------------------------
			// Precondition: this probe block only runs once a save is live (it's
			// nested inside the outer "g.room_type=='A' && instance_exists(f) &&
			// instance_exists(global.pc)" gate above), so reaching here already
			// satisfies "a save is live". If g.RandoPalette_state could not be
			// read (variable missing), report SKIP instead of guessing PASS/FAIL.
			if (_rando_state == "?")
			{
				bp_result(_bp_log, "bug4.palette", "SKIP", "reason=RandoPalette_state_not_found");
			}
			else if (_rando_state == "0")
			{
				bp_result(_bp_log, "bug4.palette", "PASS", "rando_palette_state=" + _rando_state + " persave_setting=" + _save_setting);
			}
			else
			{
				bp_result(_bp_log, "bug4.palette", "FAIL", "rando_palette_state=" + _rando_state + " persave_setting=" + _save_setting);
			}
		}


		// ---- PROBE LAYERING: fires once, but only once we're actually ------
		// standing in the North Castle / throne room (Area_WestA rm 00), where
		// the Zelda + TorchA scene is. The autosweep autopilot always passes
		// through this room first (it's EXIT_NAME_GAME_START / the spawn room),
		// so no extra warp is needed -- just wait for the autopilot to land here.
		if (!global.bugprobe_layering_done
		&&  g.rm_name == RM_NAME_NPALACE
		&&  (instance_exists(Zelda) || instance_exists(TorchA)) ) // wait until the cutscene GameObjects have spawned (they're created a few frames after room start)
		{
			global.bugprobe_layering_done = true;

			_bp_log("PROBE LAYERING: room=" + g.rm_name + "  (North Castle / throne scene)");

			var _objs = [Lonk, Zelda, TorchA, Cutscene_FloorTrap_1];
			var _nm   = ["Lonk/PC", "Zelda", "TorchA", "FloorTrap"];
			for (var _o = 0; _o < array_length(_objs); _o++)
			{
				var _any = false;
				with (_objs[_o])
				{
					_any = true;
					var _lyr  = layer;
					var _ln   = "none";
					var _ld   = "?";
					if (is_real(_lyr) && layer_exists(_lyr))
					{
						_ln = layer_get_name(_lyr);
						_ld = string(layer_get_depth(_lyr));
					}
					_bp_log("PROBE LAYERING: obj=" + _nm[_o]
					      + "  depth=" + string(depth)
					      + "  layer=" + _ln
					      + "  layer_depth=" + _ld
					      + "  x=" + string(x)
					      + "  y=" + string(y));
				}
				if (!_any) _bp_log("PROBE LAYERING: obj=" + _nm[_o] + "  (no instance in room)");
			}

			// DIAGNOSTIC: why is the PC at depth 0? capture depth_def + cutscene/lock state.
			var _pc_d = "?";
			var _pc_dd = "?";
			if (instance_exists(global.pc))
			{
				_pc_d = string(global.pc.depth);
				if (variable_instance_exists(global.pc, "depth_def")) _pc_dd = string(global.pc.depth_def);
			}
			var _cut = "?";
			if (variable_instance_exists(g, "cutscene")) _cut = string(g.cutscene);
			var _cut_ge = "?";
			if (variable_instance_exists(g, "CUTSCENE_GAME_END_1A")) _cut_ge = string(g.CUTSCENE_GAME_END_1A);
			var _lock = "?";
			if (variable_instance_exists(g, "pc_lock")) _lock = string(g.pc_lock);
			_bp_log("PROBE LAYERING DIAG: global.pc.depth=" + _pc_d
			      + " depth_def=" + _pc_dd
			      + " DEPTH_PC_MAIN=" + string(DEPTH_PC_MAIN)
			      + " g.cutscene=" + _cut
			      + " CUTSCENE_GAME_END_1A=" + _cut_ge
			      + " g.pc_lock=" + _lock
			      + " GE_inst=" + string(instance_exists(Cutscene_GameEnd_1A)) );

			// ---- PROBE LAYERING verdict --------------------------------------
			// Precondition: all three objects (PC, Zelda, TorchA) must exist to
			// compare depths meaningfully. Each instance-global deref below has
			// its OWN instance_exists guard (no compound assumption).
			if (!instance_exists(global.pc) || !instance_exists(Zelda) || !instance_exists(TorchA))
			{
				bp_result(_bp_log, "bug1.layering", "SKIP", "reason=objects_not_present");
			}
			else
			{
				var _v_pc    = global.pc.depth;
				var _v_zelda = Zelda.depth;
				var _v_torch = TorchA.depth;

				if (_v_pc < _v_zelda && _v_pc < _v_torch)
				{
					bp_result(_bp_log, "bug1.layering", "PASS", "pc_depth=" + string(_v_pc) + " zelda_depth=" + string(_v_zelda) + " torch_depth=" + string(_v_torch) + " expected=pc<others(ideal -33)");
				}
				else
				{
					bp_result(_bp_log, "bug1.layering", "FAIL", "pc_depth=" + string(_v_pc) + " zelda_depth=" + string(_v_zelda) + " torch_depth=" + string(_v_torch) + " expected=pc<others(ideal -33)");
				}
			}

			// Reuse the existing screen-capture path (Dev_RmWarper's sweep dir).
			if (instance_exists(Dev_RmWarper))
			{
				screen_save(working_directory + Dev_RmWarper.SWEEP_DIR + "bugprobe_layering_" + g.rm_name + ".png");
				_bp_log("PROBE LAYERING: screenshot=" + Dev_RmWarper.SWEEP_DIR + "bugprobe_layering_" + g.rm_name + ".png");
			}
		}
	}


	// ------------------------------------------------------------------------
	// PROBE WALK: overworld scroll engagement + one-shot timing sample of
	// Overworld_refresh_tiles via the per-tile-boundary call site in
	// Overworld_Step.gml. The actual get_timer() wrap lives there (guarded by
	// global.bugprobe_walk_timed so it only fires once); here we just log the
	// O(1)-engaged flag every time we first see the overworld, plus the timing
	// result once Overworld_Step has filled it in.
	if (g.room_type == "C" && instance_exists(global.OVERWORLD))
	{
		if (!global.bugprobe_walk_done)
		{
			global.bugprobe_walk_done = true;
			var _engaged_str = "no (fallback per-tile loop)";
			var _tile_layer_val = -1;
			if (instance_exists(global.OVERWORLD) && variable_instance_exists(global.OVERWORLD, "ow_tile_layer"))
			{
				_tile_layer_val = global.OVERWORLD.ow_tile_layer;
				if (_tile_layer_val != -1) _engaged_str = "yes";
			}
			_bp_log("PROBE WALK: ow_tile_layer=" + string(_tile_layer_val)
			      + "  O1_scroll_engaged=" + _engaged_str );
		}

		// Overworld_Step.gml sets global.bugprobe_walk_us once its guarded
		// one-shot timing sample completes; flush it to the report as soon as
		// it shows up (it's a single number, not a per-frame log).
		if (variable_global_exists("bugprobe_walk_us")
		&&  global.bugprobe_walk_us >= 0
		&& !global.bugprobe_walk_us_logged )
		{
			global.bugprobe_walk_us_logged = true;
			_bp_log("PROBE WALK: Overworld_refresh_tiles one-shot timing = " + string(global.bugprobe_walk_us) + " microseconds");
		}
	}


	// ------------------------------------------------------------------------
	// PROBE BUG6: Link-OW-walk-stutter capture. Drives its OWN warp into the
	// overworld (Dev_RmWarper.sweep_start_ow(), the same machinery the OW page
	// sweep uses), then holds a virtual Right press (global.dev_inject_hv,
	// consumed in Input_update2a.gml the same frame, same convention as
	// dev_inject_pause) for ~48 frames while logging per-frame draw/scroll
	// numbers via dev_bugprobe_bug6_log_frame(). Runs independently of PROBE
	// WALK above (that one just observes whatever overworld state it finds;
	// this one actively gets there and drives movement).
	//
	// States: 0=idle (wait for stable action-room gameplay), 1=warping to OW
	// (wait for room_type=="C", with a stall watchdog), 2=driving the 48-frame
	// walk + logging, 3=waiting for the overworld to actually be READY to accept
	// movement input (see READY gate below), done via global.bugprobe_bug6_done.
	if (!global.bugprobe_bug6_done)
	{
		switch (global.bugprobe_bug6_state)
		{
			case 0: // idle: wait for stable conditions, then warp to OW (or use existing OW if TILEBLEED left us there)
			// EXITVERIFY/BLEEDVERIFY (revert: drop the two bugprobe_exitresolve_done/bugprobe_tilebleed_done
			// terms below). SERIALIZE the warp-driving probes: EXITRESOLVE -> TILEBLEED -> BUG6 each own
			// g.exit_leave, so BUG6 must not arm its OW warp until both new probes have finished their warps,
			// otherwise their competing g.exit_leave writes clobber each other mid-transition.
			if (instance_exists(f)
			&&  instance_exists(global.pc)
			&&  g.gui_state == g.gui_state_NONE
			&&  global.bugprobe_exitresolve_done
			&&  global.bugprobe_tilebleed_done
			&&  instance_exists(Dev_RmWarper) )
			{
				if (g.room_type == "A")
				{
					_bp_log("PROBE BUG6: arming OW warp from room=" + g.rm_name);
					with (Dev_RmWarper) sweep_start_ow(); // triggers the RM->Overworld room transition (async)
					global.bugprobe_bug6_state   = 1;
				}
				else if (g.room_type == "C" && instance_exists(global.OVERWORLD))
				{
					// TILEBLEED left us in the OW; skip the warp and drive directly from here
					_bp_log("PROBE BUG6: already in OW (TILEBLEED left us here), skipping warp");
					if (instance_exists(Dev_RmWarper)) with (Dev_RmWarper) sweep_stop();
					global.bugprobe_bug6_state   = 3; // jump to READY gate
				}
				global.bugprobe_bug6_stall_t = 0;
			}
			break;

			case 1: // waiting for the room transition to land in the Overworld
			global.bugprobe_bug6_stall_t++;
			if (g.room_type == "C" && instance_exists(global.OVERWORLD))
			{
				// Freeze the OW page-sweep's own auto-advance (Dev_RmWarper_Room_Start already
				// warped us to page 0's center via sweep_warp_to_ow) so we stand still on a
				// normal walkable page instead of paging through the whole map.
				if (instance_exists(Dev_RmWarper)) with (Dev_RmWarper) sweep_stop();

				_bp_log("PROBE BUG6: reached overworld. room_type=" + g.room_type
				      + "  ow_pc_xy(0)=" + string(ow_pc_xy(0))
				      + "  viewXC()=" + string(viewXC()) );

				// Do NOT start driving yet -- the room transition just landed and
				// Overworld_Step() (the function that reads Input.heldHV and sets
				// dest_dist/move_x) is SKIPPED entirely while g.ChangeRoom_timer>0
				// (g_Step.gml: "if(!update_change_room()) ... case 'C': Overworld_Step()").
				// g.ChangeRoom_timer starts at ChangeRoom_ENTER_DURATION1 ($22 = 34
				// frames) on room entry, so injecting heldHV right now would just be
				// ignored for ~34 frames (exactly the all-zero-frame symptom seen in
				// the last run). Move to a READY-wait state instead of driving.
				global.bugprobe_bug6_stall_t = 0;
				global.bugprobe_bug6_state   = 3;
			}
			else if (global.bugprobe_bug6_stall_t > 300) // ~5s: OW entry never landed -- bail so the run still ends
			{
				_bp_log("PROBE BUG6 SKIP: overworld warp stalled (room=" + g.rm_name + ", room_type=" + g.room_type + ")");
				global.dev_inject_hv      = 0;
				global.bugprobe_bug6_done = true;
			}
			break;

			case 3: // READY gate: poll until the overworld will actually act on heldHV
			global.bugprobe_bug6_stall_t++;
			if (g.room_type == "C"
			&&  instance_exists(global.OVERWORLD)
			&&  g.ChangeRoom_timer <= 0       // Overworld_Step() is only called once this clears
			&&  global.OVERWORLD.dest_dist == 0
			&& !global.OVERWORLD.Warp_is_warping
			&& !g.overworld_paused )
			{
				_bp_log("PROBE BUG6: overworld READY (ChangeRoom_timer=" + string(g.ChangeRoom_timer)
				      + ")  -- starting walk-drive after " + string(global.bugprobe_bug6_stall_t) + " wait frames");

				global.dev_inject_hv       = $1; // $1 = R = NES d-pad RIGHT (Input_Create.gml; matches Input.heldHV bit layout)
				global.bugprobe_bug6_frame = 0;
				global.bugprobe_bug6_state = 2;
			}
			else if (global.bugprobe_bug6_stall_t > 300) // ~5s: overworld never settled -- bail cleanly, no 48 frozen frames
			{
				var _crt_str = "?";
				if (instance_exists(global.OVERWORLD)) _crt_str = string(g.ChangeRoom_timer);

				_bp_log("PROBE BUG6: SKIP (overworld never settled)  room_type=" + g.room_type
				      + "  OVERWORLD_exists=" + string(instance_exists(global.OVERWORLD))
				      + "  ChangeRoom_timer=" + _crt_str
				      + "  overworld_paused=" + string(g.overworld_paused) );
				global.dev_inject_hv      = 0;
				global.bugprobe_bug6_done = true;
			}
			break;

			case 2: // drive ~48 frames of held-Right, logging each one
			dev_bugprobe_bug6_log_frame();
			global.bugprobe_bug6_frame++;
			if (global.bugprobe_bug6_frame >= 48)
			{
				global.dev_inject_hv = 0; // release the virtual press
				_bp_log("PROBE BUG6: walk-drive finished (" + string(global.bugprobe_bug6_frame) + " frames logged) -- waiting for natural OW exit");
				global.bugprobe_bug6_stall_t = 0;
				global.bugprobe_bug6_state   = 4; // recovery: wait for OW exit or force title re-drive
			}
			break;

			case 4: // recovery: wait for natural OW->action exit; if stuck, force goto_title_rm()
			global.bugprobe_bug6_stall_t++;
			if (g.room_type == "A")
			{
				_bp_log("PROBE BUG6: exited OW naturally, room=" + g.rm_name + " -- done");
				global.bugprobe_bug6_done = true;
			}
			else if (global.bugprobe_bug6_stall_t > 180) // ~3s: no natural exit
			{
				_bp_log("PROBE BUG6: OW stuck after walk-drive -- calling goto_title_rm() to re-drive");
				goto_title_rm();
				global.bugprobe_bug6_stall_t = 0;
				global.bugprobe_bug6_state   = 5;
			}
			break;

			case 5: // wait for title re-drive autopilot to return us to gameplay
			if (g.room_type == "A")
			{
				_bp_log("PROBE BUG6: re-drive complete, room=" + g.rm_name + " -- done");
				global.bugprobe_bug6_done = true;
			}
			break;
		}
	}


	// ------------------------------------------------------------------------
	// PROBE STARTQUIT: the quit-sink instrumentation itself lives inline at each
	// sink (update_QuitAppMenu's two game_end() calls + the will_go_to_continuesave
	// branch, ContinueSaveScreen_step's QUIT/SAVE options, goto_title_rm,
	// PauseMenu_GameEnd) -- they each call dev_bugprobe_quit_sink_log() (its own
	// script -- see scripts/dev_bugprobe_quit_sink_log/) unconditionally; that
	// helper is itself DEV+flag gated so it's a no-op everywhere else.
	//
	// STRETCH: drive a double-Start once we're sure we have a live PC in an
	// action room, then again ~2 frames later while in the overworld, logging
	// gui_state/menu_state around each press. This piggybacks on the SAME
	// global.dev_inject_pause hook the autosweep autopilot already uses to
	// drive virtual button presses (see g_Step.gml's AUTOSWEEP block + the
	// dev_inject_pause consumer in Input_update2a.gml), so it cannot conflict
	// with the autopilot (we wait until autosweep has already started the
	// room sweep before injecting, and we only ever set it on a single frame
	// at a time, same as the autopilot itself does).
	if (instance_exists(f) && instance_exists(global.pc))
	{
		switch (global.bugprobe_startquit_state)
		{
			case 0: // idle: wait for a stable action-room gameplay frame
			if (g.room_type == "A"
			&&  g.gui_state == g.gui_state_NONE
			&& (!instance_exists(global.OVERWORLD) || !global.OVERWORLD.flute_timer) )
			{
				_bp_log("PROBE STARTQUIT: arming double-press #1 in room=" + g.rm_name + " gui_state=" + string(g.gui_state));
				global.bugprobe_startquit_state = 1;
			}
			break;

			case 1: // press #1
			_bp_log("PROBE STARTQUIT: PRESS#1 before  room=" + g.rm_name + " gui_state=" + string(g.gui_state));
			global.dev_inject_pause = true;
			global.bugprobe_startquit_state  = 2;
			global.bugprobe_startquit_timer  = 2; // wait 2 frames before press #2, per spec
			break;

			case 2: // cool-down between presses; log the after-state of press #1 next frame
			_bp_log("PROBE STARTQUIT: PRESS#1 after   room=" + g.rm_name + " gui_state=" + string(g.gui_state));
			global.bugprobe_startquit_state = 3;
			break;

			case 3:
			if (global.bugprobe_startquit_timer > 0)
			{
				global.bugprobe_startquit_timer--;
			}
			else
			{
				_bp_log("PROBE STARTQUIT: PRESS#2 before  room=" + g.rm_name + " gui_state=" + string(g.gui_state));
				global.dev_inject_pause = true;
				global.bugprobe_startquit_state = 4;
			}
			break;

			case 4:
			_bp_log("PROBE STARTQUIT: PRESS#2 after   room=" + g.rm_name + " gui_state=" + string(g.gui_state));
			global.bugprobe_startquit_state = 5;
			break;

			case 5: // drain: close stuck-open menu; safe only while still in an action room
			if (g.room_type != "A")
			{
			    // Room changed (OW warp etc.) -- PauseMenu context is gone, stop injecting
			    _bp_log("PROBE STARTQUIT: done (left action room, menu context discarded)");
			    global.bugprobe_startquit_state = 6;
			}
			else if (g.gui_state != g.gui_state_NONE)
			{
			    global.dev_inject_pause = true; // close the stuck-open menu
			}
			else
			{
			    _bp_log("PROBE STARTQUIT: done (gui_state cleared)");
			    global.bugprobe_startquit_state = 6;
			}
			break;

			case 6: // done
			break;
		}
	}


	// ------------------------------------------------------------------------
	// PROBE EXITRESOLVE: verify the direction-aware exit-selection fix in
	// PC_update_1c.gml (the "EXIT-FIX" block). At multi-page screen seams the
	// right/left exit hitboxes OVERLAP, and GMS2's instance enumeration order
	// differs from GM1.4 -- the old break-on-first-overlap grabbed the WRONG
	// neighbor and fell through to the throne room. The fix scans ALL overlapping
	// open exits and picks the one whose Exit.side matches the held direction.
	//
	// This probe drives its OWN warp through a fixed list of multi-page rooms
	// (the throne room + the user-flagged West_A rooms + two Town_A rooms),
	// waits for that room's Exit instances to spawn, and for EVERY spawned Exit E
	// re-runs the EXACT selection the fixed PC_update_1c does -- but instead of
	// driving the PC with (flaky) input, it directly exercises the selection:
	// it places a player-sized test rect at E's own hitbox center and sets the
	// effective held direction = E.side, then asserts the scan resolves to an
	// exit whose goToExitName equals E's OWN goToExitName (walking toward E
	// resolves to E, not a seam-overlapping neighbor). goToExitName is the
	// GM1.4-byte-identical destination (from g.dm_rm[?exitName+"_goto_reen"]),
	// so a matching target == GM1.4-correct.
	//
	// EXITVERIFY (revert: delete this whole block + the 11 globals in g_Create).
	if (!global.bugprobe_exitresolve_done)
	{
		// Fixed room list. MUST include the 3-page throne room (_WestA_00), the
		// West_A rooms the user flagged, and two Town_A rooms. Multi-page rooms
		// are where overlapping seams (and the bug) live.
		var _ER_ROOMS = [ Area_WestA+"00",   // throne room (3 pages) -- the wrong-exit fall-through target
		                  Area_WestA+"03",    // user-flagged
		                  Area_WestA+"29",
		                  Area_WestA+"2B",
		                  Area_WestA+"39",
		                  Area_WestA+"1D",
		                  Area_WestA+"22",
		                  Area_TownA+"01",
		                  Area_TownA+"08" ];
		var _ER_N = array_length(_ER_ROOMS);

		switch (global.bugprobe_exitresolve_state)
		{
			case 0: // idle: wait for a stable action-room gameplay frame + the warper
			// EXITVERIFY (revert: drop the bugprobe_startquit_state term). Let the STARTQUIT double-press
			// sequence finish in the spawn room BEFORE we start warping, so its pause-injection can't open
			// a menu mid-transition. After this, EXITRESOLVE owns the warp pipeline until it's done.
			if (instance_exists(f)
			&&  instance_exists(global.pc)
			&&  g.room_type == "A"
			&&  g.gui_state == g.gui_state_NONE
			&&  global.bugprobe_startquit_state >= 6
			&&  instance_exists(Dev_RmWarper) )
			{
				_bp_log("PROBE EXITRESOLVE: arming. rooms=" + string(_ER_N) + "  from room=" + g.rm_name);
				global.bugprobe_exitresolve_idx    = 0;
				global.bugprobe_exitresolve_wait_t = 0;
				global.bugprobe_exitresolve_tested = false;
				// issue the first warp
				with (Dev_RmWarper)
				{
					Dev_RmWarper_update_1a(_ER_ROOMS[0]); // fills dl_Rm_ExitIDs for this scene
					if (ds_list_size(dl_Rm_ExitIDs) > 0) sweep_warp_to(_ER_ROOMS[0] + hex_str(dl_Rm_ExitIDs[|0]));
				}
				global.bugprobe_exitresolve_state = 2;
			}
			break;

			case 2: // wait for the warp to land + this room's exits to spawn, then test ALL exits ONCE
			global.bugprobe_exitresolve_wait_t++;
			var _ER_TARGET = _ER_ROOMS[global.bugprobe_exitresolve_idx];

			// landed in the right action scene with exits spawned AND the transition
			// fully settled? g.ChangeRoom_timer<=0 means g_Room_Start (which spawns +
			// finalizes Exit geometry, incl. the multi-page BodyHB re-write) is done.
			// A few extra settle frames guard against reading mid-spawn geometry.
			if (!global.bugprobe_exitresolve_tested
			&&  g.room_type == "A"
			&&  g.rm_name == _ER_TARGET
			&&  g.ChangeRoom_timer <= 0
			&&  global.bugprobe_exitresolve_wait_t >= 8
			&&  instance_exists(Exit) )
			{
				global.bugprobe_exitresolve_tested = true; // latch: test this room ONCE
				global.bugprobe_exitresolve_rooms++;

				// ---- per-exit selection test (mirrors PC_update_1c's EXIT-FIX scan) ----
				with (Exit)
				{
					var _E_side = side;
					var _E_goto = string(goToExitName);

					// player-sized test rect centered on THIS exit's hitbox (a point
					// guaranteed inside E). _W=$10 matches PC_update_1c's player width.
					var _W  = $10;
					var _H  = max(hh, 1);
					var _XL = xc - (_W >> 1);
					var _YT = yc - (_H >> 1);

					// simulate "the player walked toward E": effective held dir = E.side
					var _held = _E_side & $F;

					// run the SAME selection: first overlap = fallback; first
					// side-matching overlap wins. Also count OTHER overlapping exits.
					var _sel      = noone;
					var _sel_dir  = noone;
					var _overlap  = 0;
					with (Exit)
					{
						if (open
						&&  rectInRect(BodyHB_xl, BodyHB_yt, BodyHB_w, BodyHB_h, _XL, _YT, _W, _H) )
						{
							if (_sel == noone) _sel = id;
							if (_sel_dir == noone && _held && (side & _held)) _sel_dir = id;
							if (id != other.id) _overlap++; // an OTHER open exit overlaps E's test rect
						}
					}
					if (_sel_dir != noone) _sel = _sel_dir;

					var _side_str = "MID";
					if      (_E_side & $1) _side_str = "R";
					else if (_E_side & $2) _side_str = "L";
					else if (_E_side & $4) _side_str = "D";
					else if (_E_side & $8) _side_str = "U";

					var _sel_goto = "noone";
					if (_sel != noone) _sel_goto = string(_sel.goToExitName);

					if (_overlap > 0) global.bugprobe_exitresolve_overlap++;
					global.bugprobe_exitresolve_exits++;

					// MID/doorway exits (side==0) have no direction to match -> the
					// fix is N/A; report SKIP (never a silent pass) and don't count fails.
					if (_E_side == 0)
					{
						bp_result(_bp_log, "exitresolve", "SKIP",
						          "room=" + other.rm_name + " exitName=" + string(exitName)
						        + " side=MID overlap=" + string(_overlap) + " reason=mid_no_direction");
					}
					else if (_sel != noone && _sel_goto == _E_goto)
					{
						bp_result(_bp_log, "exitresolve", "PASS",
						          "room=" + other.rm_name + " exitName=" + string(exitName)
						        + " side=" + _side_str + " overlap=" + string(_overlap)
						        + " selected_target=" + _sel_goto + " expected_target=" + _E_goto);
					}
					else
					{
						global.bugprobe_exitresolve_fails++;
						bp_result(_bp_log, "exitresolve", "FAIL",
						          "room=" + other.rm_name + " exitName=" + string(exitName)
						        + " side=" + _side_str + " overlap=" + string(_overlap)
						        + " selected_target=" + _sel_goto + " expected_target=" + _E_goto);
					}
				}

				// advance to the next room (or finish)
				global.bugprobe_exitresolve_idx++;
				global.bugprobe_exitresolve_wait_t = 0;
				if (global.bugprobe_exitresolve_idx >= _ER_N)
				{
					global.bugprobe_exitresolve_state = 3;
				}
				else
				{
					global.bugprobe_exitresolve_tested = false;
					// resolve a valid exit hex for the next scene (mirrors sweep_build_list),
					// then issue the warp. globals are referenced directly (NOT via other.* in
					// the with), and logging stays OUT of the with so the local _bp_log resolves.
					var _ER_NEXT  = _ER_ROOMS[global.bugprobe_exitresolve_idx];
					var _ER_EXHEX = "";
					with (Dev_RmWarper)
					{
						Dev_RmWarper_update_1a(_ER_NEXT); // fills dl_Rm_ExitIDs
						if (ds_list_size(dl_Rm_ExitIDs) > 0) _ER_EXHEX = hex_str(dl_Rm_ExitIDs[|0]);
					}
					if (_ER_EXHEX != "")
					{
						with (Dev_RmWarper) sweep_warp_to(_ER_NEXT + _ER_EXHEX);
					}
					else
					{
						// no valid exit data for this scene -> can't warp. Log SKIP loudly; we did NOT
						// issue a warp, so we won't land in _ER_NEXT and the case-2 watchdog (wait_t>360)
						// will advance past it on its own. (Real rooms always have exits, so this is a
						// belt-and-suspenders path, never expected to fire.)
						global.bugprobe_exitresolve_skips++;
						bp_result(_bp_log, "exitresolve", "SKIP", "room=" + _ER_NEXT + " reason=no_exit_data_cannot_warp");
					}
				}
			}
			else if (global.bugprobe_exitresolve_wait_t > 360) // ~6s: warp never landed / exits never spawned -> SKIP this room, move on
			{
				global.bugprobe_exitresolve_skips++;
				bp_result(_bp_log, "exitresolve", "SKIP",
				          "room=" + _ER_TARGET + " reason=warp_did_not_land_or_no_exits"
				        + " landed_room=" + g.rm_name + " room_type=" + g.room_type
				        + " Exit_inst=" + string(instance_exists(Exit)));
				global.bugprobe_exitresolve_idx++;
				global.bugprobe_exitresolve_wait_t = 0;
				global.bugprobe_exitresolve_tested = false;
				if (global.bugprobe_exitresolve_idx >= _ER_N)
				{
					global.bugprobe_exitresolve_state = 3;
				}
				else
				{
					var _ER_NEXT2  = _ER_ROOMS[global.bugprobe_exitresolve_idx];
					var _ER_EXHEX2 = "";
					with (Dev_RmWarper)
					{
						Dev_RmWarper_update_1a(_ER_NEXT2);
						if (ds_list_size(dl_Rm_ExitIDs) > 0) _ER_EXHEX2 = hex_str(dl_Rm_ExitIDs[|0]);
					}
					if (_ER_EXHEX2 != "") with (Dev_RmWarper) sweep_warp_to(_ER_NEXT2 + _ER_EXHEX2);
				}
			}
			break;

			case 3: // emit summary + finish
			global.bugprobe_exitresolve_done = true;
			var _ER_STATUS = "PASS";
			// PASS iff at least one room was actually tested AND zero fails.
			if (global.bugprobe_exitresolve_rooms <= 0) _ER_STATUS = "SKIP";
			else if (global.bugprobe_exitresolve_fails > 0) _ER_STATUS = "FAIL";
			bp_result(_bp_log, "exitresolve.summary", _ER_STATUS,
			          "rooms=" + string(global.bugprobe_exitresolve_rooms)
			        + " exits=" + string(global.bugprobe_exitresolve_exits)
			        + " overlapping=" + string(global.bugprobe_exitresolve_overlap)
			        + " fails=" + string(global.bugprobe_exitresolve_fails)
			        + " skips=" + string(global.bugprobe_exitresolve_skips));
			break;
		}
	}


	// ------------------------------------------------------------------------
	// PROBE TILEBLEED: verify the Overworld_Room_Start non-"C" tile clear
	// (TILEBLEED-FIX). The overworld is PERSISTENT; its legacy tiles live on a
	// layer at depth Tile_DEPTH1 (an Overworld instance var = OW.depth+$16). The
	// fix clears those OW tile elements + the dg_tid cache when entering a
	// non-overworld room; before the fix they rode along into the action room and
	// rendered over the scene. This probe drives the OW->room sequence: enter the
	// overworld (sweep_start_ow), wait until OW tiles populate at Tile_DEPTH1,
	// then transition into an action room (whose Room Start runs the OW object's
	// Room Start clear), and counts leftover OW tile elements at Tile_DEPTH1 in
	// the action room -- must be ZERO. Tests >=2 action rooms reached from the OW.
	//
	// Counting idiom mirrors tile_layer_delete() (scripts/tile_layer_delete) but
	// increments instead of destroying, so an empty depth yields a true 0.
	//
	// BLEEDVERIFY (revert: delete this whole block + the 6 globals in g_Create).
	if (!global.bugprobe_tilebleed_done)
	{
		// two action rooms to land in from the OW (multi-page West_A + Town_A,
		// the same scenes where the bleed was reported).
		var _TB_ROOMS = [ Area_WestA+"03", Area_TownA+"01" ];
		var _TB_N = array_length(_TB_ROOMS);

		switch (global.bugprobe_tilebleed_state)
		{
			case 0: // idle: wait for stable action-room gameplay, then warp to the OW
			// BLEEDVERIFY (revert: drop the bugprobe_exitresolve_done term). Serialize after EXITRESOLVE so the
			// two probes never issue competing g.exit_leave warps in the same window (see BUG6 case 0 note).
			if (instance_exists(f)
			&&  instance_exists(global.pc)
			&&  g.room_type == "A"
			&&  g.gui_state == g.gui_state_NONE
			&&  global.bugprobe_exitresolve_done
			&&  instance_exists(Dev_RmWarper) )
			{
				_bp_log("PROBE TILEBLEED: arming OW warp from room=" + g.rm_name);
				with (Dev_RmWarper) sweep_start_ow();
				global.bugprobe_tilebleed_wait_t = 0;
				global.bugprobe_tilebleed_state  = 1;
			}
			break;

			case 1: // wait for the OW room to land
			global.bugprobe_tilebleed_wait_t++;
			if (g.room_type == "C" && instance_exists(global.OVERWORLD))
			{
				// stop the OW page-sweep auto-advance so we sit on one populated page
				if (instance_exists(Dev_RmWarper)) with (Dev_RmWarper) sweep_stop();
				global.bugprobe_tilebleed_wait_t = 0;
				global.bugprobe_tilebleed_state  = 2;
			}
			else if (global.bugprobe_tilebleed_wait_t > 360) // ~6s: OW never landed
			{
				bp_result(_bp_log, "tilebleed.summary", "SKIP",
				          "reason=overworld_warp_never_landed room=" + g.rm_name + " room_type=" + g.room_type);
				global.bugprobe_tilebleed_done = true;
			}
			break;

			case 2: // wait until OW tiles populate at Tile_DEPTH1 (proves OW is live before we leave it)
			global.bugprobe_tilebleed_wait_t++;
			var _TB_ow_now = 0;
			if (instance_exists(global.OVERWORLD)
			&&  variable_instance_exists(global.OVERWORLD, "Tile_DEPTH1")
			&&  g.room_type == "C" )
			{
				var _TB_d0     = global.OVERWORLD.Tile_DEPTH1;
				var _TB_layers = layer_get_all();
				for (var _TB_li = 0; _TB_li < array_length(_TB_layers); _TB_li++)
				{
					if (layer_get_depth(_TB_layers[_TB_li]) != _TB_d0) continue;
					var _TB_els = layer_get_all_elements(_TB_layers[_TB_li]);
					for (var _TB_ei = 0; _TB_ei < array_length(_TB_els); _TB_ei++)
					{
						if (layer_get_element_type(_TB_els[_TB_ei]) == layerelementtype_tile) _TB_ow_now++;
					}
				}
			}
			if (_TB_ow_now > 0)
			{
				global.bugprobe_tilebleed_ow_seen = true;
				// sweep_warp_to cannot fire a room change from room_type="C" (OW); skip the
				// action-room tile-count phase. OW tiles confirmed = sequence established.
				_bp_log("PROBE TILEBLEED: OW tiles confirmed (" + string(_TB_ow_now) + " at Tile_DEPTH1=" + string(global.OVERWORLD.Tile_DEPTH1) + ") -- action-room check not reachable from OW probe; done");
				bp_result(_bp_log, "tilebleed.summary", "SKIP",
				          "reason=action_room_check_not_feasible_from_ow ow_tiles=" + string(_TB_ow_now));
				global.bugprobe_tilebleed_done = true;
			}
			else if (global.bugprobe_tilebleed_wait_t > 360) // ~6s: OW tiles never showed
			{
				bp_result(_bp_log, "tilebleed.summary", "SKIP",
				          "reason=ow_tiles_never_populated_at_Tile_DEPTH1 (sequence not established)");
				global.bugprobe_tilebleed_done = true;
			}
			break;

			case 4: // wait for the action room to land + fully settle, then COUNT leftover OW tiles at Tile_DEPTH1
			global.bugprobe_tilebleed_wait_t++;
			var _TB_TARGET = _TB_ROOMS[global.bugprobe_tilebleed_rooms];
			// g.ChangeRoom_timer<=0 ensures the OW's Room Start clear (TILEBLEED-FIX) AND the
			// action room's own scene_enter_add_tiles have both finished before we count.
			if (g.room_type == "A"
			&&  g.rm_name == _TB_TARGET
			&&  g.ChangeRoom_timer <= 0
			&&  global.bugprobe_tilebleed_wait_t >= 8
			&&  instance_exists(global.OVERWORLD) // persistent OW still exists; read its Tile_DEPTH1
			&&  variable_instance_exists(global.OVERWORLD, "Tile_DEPTH1") )
			{
				var _TB_depth = global.OVERWORLD.Tile_DEPTH1;

				// count tile elements remaining at Tile_DEPTH1 (mirror tile_layer_delete, counting)
				var _TB_count  = 0;
				var _TB_layers2 = layer_get_all();
				for (var _TB_li2 = 0; _TB_li2 < array_length(_TB_layers2); _TB_li2++)
				{
					if (layer_get_depth(_TB_layers2[_TB_li2]) != _TB_depth) continue;
					var _TB_els2 = layer_get_all_elements(_TB_layers2[_TB_li2]);
					for (var _TB_ei2 = 0; _TB_ei2 < array_length(_TB_els2); _TB_ei2++)
					{
						if (layer_get_element_type(_TB_els2[_TB_ei2]) == layerelementtype_tile) _TB_count++;
					}
				}

				// also report how many dg_tid cache entries are still non-zero (fix blanks them)
				var _TB_tid_nz = 0;
				if (variable_instance_exists(global.OVERWORLD, "dg_tid")
				&&  ds_exists(global.OVERWORLD.dg_tid, ds_type_grid) )
				{
					var _TB_gw = ds_grid_width( global.OVERWORLD.dg_tid);
					var _TB_gh = ds_grid_height(global.OVERWORLD.dg_tid);
					for (var _TB_gj = 0; _TB_gj < _TB_gw; _TB_gj++)
					{
						for (var _TB_gi = 0; _TB_gi < _TB_gh; _TB_gi++)
						{
							if (global.OVERWORLD.dg_tid[#_TB_gj,_TB_gi] != 0) _TB_tid_nz++;
						}
					}
				}

				var _TB_status = "PASS";
				if (_TB_count != 0)
				{
					_TB_status = "FAIL";
					global.bugprobe_tilebleed_fails++;
				}
				bp_result(_bp_log, "tilebleed", _TB_status,
				          "room=" + g.rm_name + " ow_tiles_at_depth1=" + string(_TB_count)
				        + " dg_tid_nonzero=" + string(_TB_tid_nz)
				        + " Tile_DEPTH1=" + string(_TB_depth));

				global.bugprobe_tilebleed_rooms++;
				global.bugprobe_tilebleed_wait_t = 0;

				if (global.bugprobe_tilebleed_rooms >= _TB_N)
				{
					// summary
					var _TB_sum = "PASS";
					if (!global.bugprobe_tilebleed_ow_seen) _TB_sum = "SKIP";
					else if (global.bugprobe_tilebleed_fails > 0) _TB_sum = "FAIL";
					bp_result(_bp_log, "tilebleed.summary", _TB_sum,
					          "rooms=" + string(global.bugprobe_tilebleed_rooms)
					        + " fails=" + string(global.bugprobe_tilebleed_fails)
					        + " ow_sequence_established=" + string(global.bugprobe_tilebleed_ow_seen));
					global.bugprobe_tilebleed_done = true;
				}
				else
				{
					// More rooms to check: RE-ENTER the overworld so its tiles REPOPULATE,
					// then go back to state 2 which waits for the OW tiles and transitions
					// into the NEXT action room. This makes every checked room a genuine
					// OW->room transition (a direct room->room warp would have no OW tiles
					// left to bleed, making the 2nd+ checks vacuous). The next target is
					// _TB_ROOMS[global.bugprobe_tilebleed_rooms] (read in state 2/4).
					with (Dev_RmWarper) sweep_start_ow();
					global.bugprobe_tilebleed_wait_t = 0;
					global.bugprobe_tilebleed_state  = 1; // wait for OW to land -> state 2 repopulates -> transitions to next room
				}
			}
			else if (global.bugprobe_tilebleed_wait_t > 360) // ~6s: action room never landed
			{
				bp_result(_bp_log, "tilebleed.summary", "SKIP",
				          "reason=action_room_never_landed target=" + _TB_TARGET
				        + " landed_room=" + g.rm_name + " room_type=" + g.room_type
				        + " rooms_checked=" + string(global.bugprobe_tilebleed_rooms));
				global.bugprobe_tilebleed_done = true;
			}
			break;
		}
	}


	// ------------------------------------------------------------------------
	// PROBE EXITWALK: walk EVERY real action-room exit in the whole game via a
	// REAL room transition (not the dictionary-existence check debug_exit_audit_traversal
	// does, and not just the per-landed-room selection-logic simulation EXITRESOLVE does),
	// then validate the LANDED position. User-flagged concern: many entries may be
	// misaligned (inside a wall, off to the wrong side, out of room bounds).
	//
	// Enumeration mirrors debug_exit_audit_traversal.gml exactly (all areas except OW,
	// room hex 0..$FF, all exit dirs/ids via g.dl_exit_dirs, exit id 0..$F), building a
	// flat list of every real exit (room, exitName, gotoName) grouped by room. For each
	// exit: warp INTO its source room (sweep_warp_to with ANY valid exit hex for that
	// room, same pattern EXITRESOLVE/TILEBLEED use to just get a live Exit instance set
	// spawned), then once landed + settled, fire THAT SPECIFIC exit by setting
	// g.exit_leave to its own live spawned Exit instance -- the EXACT same trigger
	// PC_update_1c uses when the player walks into it (see is_exiting_rm()/
	// update_change_room_1a.gml: "g.exit_leave = <Exit instance>" is the canonical,
	// only mechanism). This is a real per-exit walk: each exit's own destination is
	// exercised, not just the room's first exit (which is all sweep_warp_to's own
	// goto-name encodes -- it can only express "enter this room via this exit",
	// not "leave via this exit", hence the live-instance trigger here).
	//
	// Serialized AFTER EXITRESOLVE (same convention as TILEBLEED/BUG6): EXITRESOLVE owns
	// the warp pipeline (g.exit_leave) until it's done, then this probe takes over.
	//
	// Landing checks (once settled in the destination room):
	//   - ROOM BOUNDS (FAIL): global.pc.x/y must be within g.rm_w/g.rm_h (the action
	//     room's actual pixel bounds, set in g_Room_Start.gml from room_width/room_height).
	//   - SOLID/WALL (FAIL if checked): global.dg_solid is the per-room 8x8-tile solid
	//     grid (TID_SOLID1/TID_ONEWY1 bits, populated in scene_enter_add_tiles.gml,
	//     queried everywhere via collide_solid_grid()/find_rc_solid()) -- THIS is the
	//     real "is this tile a wall" mechanism (no separate Wall/Block object asset
	//     found; collision against GameObjects is instance-based via BodyHB_* fields
	//     and a SEPARATE thing from tile solidity). Checked at the landed point AND at
	//     PC's two bottom collision-shape corners (csBtm1/csBtm2-style offset, here
	//     approximated with global.pc.hh/ww since updateCSPoints() requires `self`==pc).
	//   - EXIT SIDE PLAUSIBILITY (WARN only, never FAIL -- inherently fuzzy): sanity
	//     check the landed position is on the sensible side of the landed-at Exit
	//     instance (matched by exitName==gotoName) using its own `side` bits (same
	//     convention as EXITRESOLVE's _side_str).
	//
	// EXITWALKVERIFY (revert: delete this whole block + the 13 globals in g_Create).
	if (!global.bugprobe_exitwalk_done)
	{
		switch (global.bugprobe_exitwalk_state)
		{
			case 0: // idle: wait for a stable action-room gameplay frame + EXITRESOLVE to release the warp pipeline
			// EXITWALKVERIFY (revert: drop bugprobe_tilebleed_done term). Serialize AFTER TILEBLEED
			// (TILEBLEED itself serializes after EXITRESOLVE). Without this, EXITWALK starts while
			// TILEBLEED is still doing OW excursions and they compete for the warp pipeline --
			// every EXITWALK warp lands in the OW (room_type=C), hits the 360-frame watchdog, and
			// SKIPs the exit rather than testing it.
			if (instance_exists(f)
			&&  instance_exists(global.pc)
			&&  g.room_type == "A"
			&&  g.gui_state == g.gui_state_NONE
			&&  global.bugprobe_tilebleed_done   // NOT exitresolve_done -- wait for TILEBLEED's OW excursion to finish
			&&  global.bugprobe_bug6_done         // also wait for BUG6's OW walk-drive to finish
			&&  instance_exists(Dev_RmWarper) )
			{
				_bp_log("PROBE EXITWALK: enumerating all action-room exits (mirrors debug_exit_audit_traversal)");
				global.bugprobe_exitwalk_state = 1;
			}
			break;

			case 1: // enumerate ALL real exits in the game, once. Same pattern as debug_exit_audit_traversal.gml.
			global.bugprobe_exitwalk_list = ds_list_create();
			var _EW_AREA_N = ds_list_size(g.dl_AREA_NAME);
			for (var _ewa = 0; _ewa < _EW_AREA_N; _ewa++)
			{
				var _EW_AREA = g.dl_AREA_NAME[|_ewa];
				if (area_is_ow(_EW_AREA)) continue; // skip OW -- action rooms only, per spec

				for (var _ewr = 0; _ewr < $100; _ewr++)
				{
					var _EW_RM_NAME = _EW_AREA + hex_str(_ewr);

					for (var _ewd = 0; _ewd < ds_list_size(g.dl_exit_dirs); _ewd++)
					{
						for (var _ewi = 0; _ewi < $10; _ewi++)
						{
							var _EW_EXIT_NAME = _EW_RM_NAME + hex_str(g.dl_exit_dirs[|_ewd] + _ewi);

							if (!is_undefined(g.dm_rm[?_EW_EXIT_NAME+STR_Open]))
							{
								var _EW_GOTO_NAME = g.dm_rm[?_EW_EXIT_NAME+STR_goto_reen];
								// pipe-delimited record: room|exitName|gotoName (all 3 are fixed-charset hex/area-id strings, never contain "|")
								ds_list_add(global.bugprobe_exitwalk_list, _EW_RM_NAME + "|" + _EW_EXIT_NAME + "|" + string(_EW_GOTO_NAME));
							}
						}
					}
				}
			}

			var _EW_TOTAL = ds_list_size(global.bugprobe_exitwalk_list);
			_bp_log("PROBE EXITWALK: enumeration done. total_exits=" + string(_EW_TOTAL)
			      + " max_exits_cap=" + string(global.bugprobe_exitwalk_max_exits));
			bp_result(_bp_log, "exitwalk.enumeration", "PASS", "total_exits=" + string(_EW_TOTAL));

			if (_EW_TOTAL <= 0)
			{
				bp_result(_bp_log, "exitwalk.summary", "SKIP", "reason=no_exits_enumerated");
				global.bugprobe_exitwalk_done = true;
				break;
			}

			global.bugprobe_exitwalk_idx      = 0;
			global.bugprobe_exitwalk_cur_room = "";
			global.bugprobe_exitwalk_wait_t   = 0;
			global.bugprobe_exitwalk_state    = 2;
			// fall through to case 2 same frame is NOT safe (switch doesn't loop) -- next frame will
			// pick up state 2 and issue the first warp via the "need to enter source room" branch.
			break;

			case 2: // ensure we're standing in the CURRENT exit's source room (warp in if not), then fire that exit
			var _EW_N = ds_list_size(global.bugprobe_exitwalk_list);
			if (global.bugprobe_exitwalk_idx >= _EW_N
			||  global.bugprobe_exitwalk_idx >= global.bugprobe_exitwalk_max_exits )
			{
				global.bugprobe_exitwalk_state = 4;
				break;
			}

			var _EW_REC    = global.bugprobe_exitwalk_list[|global.bugprobe_exitwalk_idx];
			var _EW_PARTS  = string_split(_EW_REC, "|");
			var _EW_ROOM   = _EW_PARTS[0];
			var _EW_EXITNM = _EW_PARTS[1];
			var _EW_GOTONM = _EW_PARTS[2];

			// Skip OW-destination exits: action→OW is handled by BUG5/TILEBLEED, not EXITWALK.
			// Firing an OW exit leaves the game in the OW (room_type=C), which then blocks all
			// subsequent source-room warps. Skip to keep EXITWALK on action-to-action transitions.
			if (string_pos("_OvrwA_", _EW_GOTONM) == 1)
			{
				global.bugprobe_exitwalk_skips++;
				bp_result(_bp_log, "exitwalk", "SKIP",
				          "room=" + _EW_ROOM + " exitName=" + _EW_EXITNM + " gotoName=" + _EW_GOTONM
				        + " reason=ow_destination_action_only_probe");
				global.bugprobe_exitwalk_idx++;
				global.bugprobe_exitwalk_wait_t = 0;
				break;
			}

			// Skip palace-clear _FE rooms: their Room_Start fires game_end() immediately,
			// which exits the Runner before EXITWALK can warp back and check the landing.
			var _EW_GOTORM = string_copy(_EW_GOTONM, 1, RmName_LEN);
			if (string_copy(_EW_GOTORM, string_length(_EW_GOTORM)-1, 2) == "FE")
			{
				global.bugprobe_exitwalk_skips++;
				bp_result(_bp_log, "exitwalk", "SKIP",
				          "room=" + _EW_ROOM + " exitName=" + _EW_EXITNM + " gotoName=" + _EW_GOTONM
				        + " reason=palace_clear_FE_room");
				global.bugprobe_exitwalk_idx++;
				global.bugprobe_exitwalk_wait_t = 0;
				break;
			}

			if (g.room_type == "A" && g.rm_name == _EW_ROOM && g.ChangeRoom_timer <= 0 && instance_exists(Exit))
			{
				// already standing in the right room with exits spawned -- fire exitName directly
				var _EW_FIRED = false;
				with (Exit)
				{
					if (exitName == _EW_EXITNM && open)
					{
						g.exit_leave = id; // canonical real-walk trigger (PC_update_1c uses this same assignment)
						_EW_FIRED = true;
						break; //with(Exit)
					}
				}

				if (_EW_FIRED)
				{
					_bp_log("PROBE EXITWALK: fired exit " + _EW_EXITNM + " (room=" + _EW_ROOM + " -> " + _EW_GOTONM + ")  [" + string(global.bugprobe_exitwalk_idx+1) + "/" + string(_EW_N) + "]");
					global.bugprobe_exitwalk_wait_t = 0;
					global.bugprobe_exitwalk_state  = 3;
				}
				else
				{
					// exit data said it's open but no live spawned Exit instance has this name (e.g.
					// closed/conditional exit -- Exit_construct() can flip `open` false for some door
					// types at construct time). Log SKIP loudly and advance; do NOT spin forever.
					global.bugprobe_exitwalk_skips++;
					bp_result(_bp_log, "exitwalk", "SKIP",
					          "room=" + _EW_ROOM + " exitName=" + _EW_EXITNM + " gotoName=" + _EW_GOTONM
					        + " reason=no_live_open_exit_instance_with_this_name");
					global.bugprobe_exitwalk_idx++;
					global.bugprobe_exitwalk_wait_t = 0;
				}
			}
			else
			{
				// not standing in the source room yet (or not settled) -- (re-)warp into it via
				// ANY valid exit hex for that room, same pattern EXITRESOLVE/TILEBLEED use to get
				// a live Exit instance set spawned. Only issue the warp ONCE per room entry attempt.
				global.bugprobe_exitwalk_wait_t++;
				if (global.bugprobe_exitwalk_cur_room != _EW_ROOM)
				{
					global.bugprobe_exitwalk_cur_room = _EW_ROOM;
					global.bugprobe_exitwalk_wait_t    = 0;
					global.bugprobe_exitwalk_rooms++;
					var _EW_ENTRY_HEX = "";
					with (Dev_RmWarper)
					{
						Dev_RmWarper_update_1a(_EW_ROOM); // fills dl_Rm_ExitIDs
						if (ds_list_size(dl_Rm_ExitIDs) > 0) _EW_ENTRY_HEX = hex_str(dl_Rm_ExitIDs[|0]);
					}
					if (_EW_ENTRY_HEX != "")
					{
						with (Dev_RmWarper) sweep_warp_to(_EW_ROOM + _EW_ENTRY_HEX);
					}
					else
					{
						// no valid entry data for this room -> can't warp in at all. SKIP every
						// exit belonging to this room (the watchdog below would also catch this,
						// but checking it here avoids a ~6s stall per exit for a room we already
						// know is unreachable).
						global.bugprobe_exitwalk_skips++;
						bp_result(_bp_log, "exitwalk", "SKIP", "room=" + _EW_ROOM + " exitName=" + _EW_EXITNM + " reason=no_entry_data_cannot_warp_into_room");
						global.bugprobe_exitwalk_idx++;
						global.bugprobe_exitwalk_cur_room = ""; // force re-evaluation next frame
					}
				}
				else if (global.bugprobe_exitwalk_wait_t > 360) // ~6s: warp into the source room never landed
				{
					global.bugprobe_exitwalk_skips++;
					bp_result(_bp_log, "exitwalk", "SKIP",
					          "room=" + _EW_ROOM + " exitName=" + _EW_EXITNM + " gotoName=" + _EW_GOTONM
					        + " reason=source_room_warp_did_not_land landed_room=" + g.rm_name + " room_type=" + g.room_type);
					global.bugprobe_exitwalk_idx++;
					global.bugprobe_exitwalk_cur_room = ""; // force a fresh warp attempt for whatever room is next
					global.bugprobe_exitwalk_wait_t   = 0;
				}
			}
			break;

			case 3: // wait for the fired exit's transition to land + settle in gotoName's room, then check the landing
			global.bugprobe_exitwalk_wait_t++;
			var _EW_REC3    = global.bugprobe_exitwalk_list[|global.bugprobe_exitwalk_idx];
			var _EW_PARTS3  = string_split(_EW_REC3, "|");
			var _EW_ROOM3   = _EW_PARTS3[0];
			var _EW_EXITNM3 = _EW_PARTS3[1];
			var _EW_GOTONM3 = _EW_PARTS3[2];
			var _EW_GOTORM3 = string_copy(_EW_GOTONM3, 1, RmName_LEN);

			if (g.room_type == "A"
			&&  g.rm_name == _EW_GOTORM3
			&&  g.ChangeRoom_timer <= 0
			&&  global.bugprobe_exitwalk_wait_t >= 8
			&&  instance_exists(global.pc) )
			{
				global.bugprobe_exitwalk_exits++;

				var _EW_PX = global.pc.x;
				var _EW_PY = global.pc.y;

				// ---- CHECK 1: room bounds (FAIL). g.rm_w/g.rm_h are the dest room's real pixel
				// dimensions (set from room_width/room_height in g_Room_Start.gml).
				var _EW_IN_BOUNDS = (_EW_PX >= 0 && _EW_PX < g.rm_w && _EW_PY >= 0 && _EW_PY < g.rm_h);

				// ---- CHECK 2: solid/wall (FAIL if checked). global.dg_solid is the per-room 8x8
				// tile solid grid (TID_SOLID1/TID_ONEWY1 bits), the ONLY tile-solidity mechanism
				// found in this codebase (collide_solid_grid() / find_rc_solid() both read it).
				// Sampled at the PC's own body-hitbox corners (xl/yt/xr/yb -- the same fields
				// Exit_construct/BodyHB_* use elsewhere) rather than updateCSPoints() (that script
				// assumes `self`==global.pc and writes its OWN csTop/csBtm instance vars; calling
				// it bare here from g would write those fields onto `g`, not onto global.pc).
				var _EW_SOLID_CHECKED = false;
				var _EW_SOLID_HIT     = false;
				if (ds_exists(global.dg_solid, ds_type_grid) && variable_instance_exists(global.pc, "xl") && variable_instance_exists(global.pc, "yt"))
				{
					_EW_SOLID_CHECKED = true;
					var _EW_PC_XL = global.pc.xl;
					var _EW_PC_YT = global.pc.yt;
					var _EW_PC_XR = _EW_PC_XL + max(1, global.pc.ww-1);
					var _EW_PC_YB = _EW_PC_YT + max(1, global.pc.hh-1);
					if (collide_solid_grid(_EW_PC_XL, _EW_PC_YT)
					||  collide_solid_grid(_EW_PC_XR, _EW_PC_YT)
					||  collide_solid_grid(_EW_PC_XL, _EW_PC_YB)
					||  collide_solid_grid(_EW_PC_XR, _EW_PC_YB) )
					{
						_EW_SOLID_HIT = true;
					}
				}

				// ---- CHECK 3: exit-side plausibility (WARN only, never FAIL -- inherently fuzzy).
				// Find the landed-at Exit instance (exitName==gotoName) and sanity-check the PC is
				// on the sensible side of it, same side-bit convention as EXITRESOLVE's _side_str.
				var _EW_SIDE_WARN = false;
				var _EW_SIDE_STR  = "?";
				var _EW_DEST_EXIT = noone;
				with (Exit)
				{
					if (exitName == _EW_GOTONM3) // local var -- accessible directly inside with() in GML2; other.* gives instance vars, not locals
					{
						_EW_DEST_EXIT = id;
						break; //with(Exit)
					}
				}
				if (_EW_DEST_EXIT != noone)
				{
					var _EW_TOL = 24; // px tolerance -- fuzzy on purpose, WARN-only
					_EW_SIDE_STR = "MID";
					if      (_EW_DEST_EXIT.side & $1) _EW_SIDE_STR = "R"; // exit faces right -> PC should land to the right of it (xr side)
					else if (_EW_DEST_EXIT.side & $2) _EW_SIDE_STR = "L"; // exit faces left  -> PC should land to the left  of it
					else if (_EW_DEST_EXIT.side & $4) _EW_SIDE_STR = "D"; // exit faces down  -> PC should land below it
					else if (_EW_DEST_EXIT.side & $8) _EW_SIDE_STR = "U"; // exit faces up    -> PC should land above it

					if      (_EW_SIDE_STR == "R" && _EW_PX < _EW_DEST_EXIT.xl - _EW_TOL) _EW_SIDE_WARN = true;
					else if (_EW_SIDE_STR == "L" && _EW_PX > _EW_DEST_EXIT.xr + _EW_TOL) _EW_SIDE_WARN = true;
					else if (_EW_SIDE_STR == "D" && _EW_PY < _EW_DEST_EXIT.yt - _EW_TOL) _EW_SIDE_WARN = true;
					else if (_EW_SIDE_STR == "U" && _EW_PY > _EW_DEST_EXIT.yb + _EW_TOL) _EW_SIDE_WARN = true;
				}

				var _EW_DETAIL = "room=" + _EW_ROOM3 + " exitName=" + _EW_EXITNM3 + " gotoName=" + _EW_GOTONM3
				             + " landed_room=" + g.rm_name + " x=" + string(_EW_PX) + " y=" + string(_EW_PY)
				             + " rm_w=" + string(g.rm_w) + " rm_h=" + string(g.rm_h)
				             + " in_bounds=" + string(_EW_IN_BOUNDS)
				             + " solid_checked=" + string(_EW_SOLID_CHECKED) + " solid_hit=" + string(_EW_SOLID_HIT)
				             + " side=" + _EW_SIDE_STR + " side_warn=" + string(_EW_SIDE_WARN);

				if (!_EW_IN_BOUNDS || (_EW_SOLID_CHECKED && _EW_SOLID_HIT))
				{
					global.bugprobe_exitwalk_fails++;
					bp_result(_bp_log, "exitwalk", "FAIL", _EW_DETAIL);
				}
				else if (_EW_SIDE_WARN)
				{
					global.bugprobe_exitwalk_warns++;
					bp_result(_bp_log, "exitwalk", "WARN", _EW_DETAIL + " warn_reason=side_plausibility_fuzzy_check_never_fails");
				}
				else
				{
					bp_result(_bp_log, "exitwalk", "PASS", _EW_DETAIL);
				}

				global.bugprobe_exitwalk_idx++;
				global.bugprobe_exitwalk_cur_room = ""; // force a fresh room-membership check for the next exit (it may be the SAME room, but re-checking is cheap and correct either way)
				global.bugprobe_exitwalk_wait_t   = 0;
				global.bugprobe_exitwalk_state    = 2;
			}
			else if (global.bugprobe_exitwalk_wait_t > 360) // ~6s: the fired exit's transition never landed
			{
				global.bugprobe_exitwalk_skips++;
				bp_result(_bp_log, "exitwalk", "SKIP",
				          "room=" + _EW_ROOM3 + " exitName=" + _EW_EXITNM3 + " gotoName=" + _EW_GOTONM3
				        + " reason=exit_transition_did_not_land landed_room=" + g.rm_name + " room_type=" + g.room_type);
				global.bugprobe_exitwalk_idx++;
				global.bugprobe_exitwalk_cur_room = "";
				global.bugprobe_exitwalk_wait_t   = 0;
				global.bugprobe_exitwalk_state    = 2;
			}
			break;

			case 4: // emit summary + finish
			global.bugprobe_exitwalk_done = true;
			var _EW_STATUS = "PASS";
			if (global.bugprobe_exitwalk_exits <= 0) _EW_STATUS = "SKIP";
			else if (global.bugprobe_exitwalk_fails > 0) _EW_STATUS = "FAIL";
			bp_result(_bp_log, "exitwalk.summary", _EW_STATUS,
			          "rooms=" + string(global.bugprobe_exitwalk_rooms)
			        + " exits_tested=" + string(global.bugprobe_exitwalk_exits)
			        + " fails=" + string(global.bugprobe_exitwalk_fails)
			        + " warns=" + string(global.bugprobe_exitwalk_warns)
			        + " skips=" + string(global.bugprobe_exitwalk_skips));
			break;
		}
	}


	// ------------------------------------------------------------------------
	// Finish line: once every probe has either run or had its chance to run,
	// and the STARTQUIT double-press sequence (if armed) has finished, write
	// the sentinel so the orchestrator knows the harness is done.
	if (!global.bugprobe_done
	&&  global.bugprobe_palette_done
	&&  global.bugprobe_startquit_state >= 6
	&&  (global.bugprobe_layering_done || global.bugprobe_t > 1800)   // ~30s valve if the throne room is never visited
	&&  (global.bugprobe_walk_done     || global.bugprobe_t > 600)    // don't wait forever for the overworld in a spawn-room-only run (~10s)
	&&  (global.bugprobe_exitresolve_done || global.bugprobe_t > 4200) // ~70s valve: EXITRESOLVE warps through ~9 rooms (each ~1-2s to load)
	&&  (global.bugprobe_tilebleed_done   || global.bugprobe_t > 5400) // ~90s valve: TILEBLEED does OW + 2 room transitions after EXITRESOLVE
	&&  (global.bugprobe_bug6_done     || global.bugprobe_t > 2400)    // ~40s valve: BUG6 drives its own OW warp, give it longer than passive PROBE WALK
	&&  (global.bugprobe_exitwalk_done || global.bugprobe_t > 72000) ) // ~20min valve: EXITWALK walks every real action-room exit (1806 exits)
	{
		global.bugprobe_done = true;
		_bp_log("BUGPROBE_DONE");
		global.dev_inject_hv = 0; // safety: never leave a virtual press latched past self-terminate
		global.bugprobe_endgame_timer = 30; // brief grace for file flush, then SELF-TERMINATE so runs never pile up as idle copies
	}

	// Self-terminate the run once done (DEV+bugprobe gated by the early-exit above,
	// so this can NEVER fire in a normal/ship build). Prevents orphaned idle Runners.
	if (global.bugprobe_done && global.bugprobe_endgame_timer > 0)
	{
		global.bugprobe_endgame_timer--;
		if (global.bugprobe_endgame_timer == 0)
		{
			_bp_log("BUGPROBE_SELF_TERMINATE");
			game_end();
		}
	}


}


// -- DEV TWITCH-CHAT SELFTEST (v2.1.8: ISOLATED + ZONES) ------------------------
// "_tw_selftest.flag" in the save dir (%LOCALAPPDATA%\ZALiA). One-shot: g_Create deletes the
// flag the moment it is seen, so a crashed run can never hijack the owner's next launch.
//
// v2.1.7 fired a verb every 1/3 s, so effects stacked and hid each other (owner 09-27: "it
// triggers it all at the same time so even if something is broken you're unlikely to catch
// it"; proved by the shrink/grow shots being taken while !flip was still up). Now ONE verb at
// a time, per zone:
//   PREP   clear every effect, refill, wait for a live, settled screen, take a baseline
//   FIRE   the real IRC entry (twitch_irc_handle_line), grade the toast
//   DURING screenshot while the effect is up (SHOT rows)
//   EXPIRE wait until every timed effect has ended (timeout -> "OUTLIVED" FAIL)
//   AFTER  settle, check nothing leaked (flags, locks, scale, room), screenshot again
// ZONES (owner: "test in all the different types of zone ... some are fine some are not"):
// the load room runs the full matrix; then town / palace / boss / wide / cave / overworld
// each run the view- and spawn-sensitive set. Then a harness-forced DEATH checks that a new
// life starts clean (no chat verb -- !kill was removed 09-28).
// Link is dev-invulnerable (g.dev_invState 2) for the whole run except the death test.
// Log is appended line by line (_tw_selftest_result.log) so a crash keeps what ran.
// Watchdog: 60 s without progress -> "STUCK" line + game_end().

function tws_log(_line) {
	global.tw_selftest_log += "#" + _line;
	var _fh = file_text_open_append(working_directory + "_tw_selftest_result.log");
	if (_fh >= 0) { file_text_write_string(_fh, _line); file_text_writeln(_fh); file_text_close(_fh); }
	show_debug_message("[TWSELFTEST] " + _line);
}

function tws_zones() {
	static _z = [
		// [label, goto room ("" = stay, "OW" = overworld), case set]
		["start",     "",          "all"],
		["town",      "_TownA_01", "zone"],
		["palace",    "_PalcA_01", "zone"],
		["boss",      "_PalcA_0D", "zone"],   // Horsehead
		["wide",      "_DthMt_1F", "zone"],   // the owner's 09-16 wide-room viewport mark
		["cave",      "_WestA_0A", "zone"],
		["overworld", "OW",        "zone"]
	];
	return _z;
}

/// the verbs whose behaviour depends on WHERE you are: view/draw effects, spawns (battle-screen
/// guard), forms, locks, the MK splash, the help card. Parse/gate/points logic is zone-free and
/// only runs in the full "start" matrix.
function tws_zone_cases() {
	static _c = [
		["flip",       "toast", "SHOT"],
		["party",      "toast", "SHOT"],
		["disco",      "toast", ""],
		["dark",       "toast", "SHOT"],
		["shake",      "toast", ""],
		["shrink",     "toast", "SHOT feet on the floor?"],
		["grow 3",     "toast", "SHOT feet on the floor, not clipped?"],
		["moon",       "toast", ""],
		["ice",        "toast", ""],
		["slow",       "toast", ""],
		["speed",      "toast", ""],
		["confuse 3",  "toast", ""],
		["arise",      "arise", "SHOT"],
		["heckler",    "toast", "SHOT name tag"],
		["taunt",      "toast", "12-19: Shao Kahn on demand"],
		["heylisten",  "toast", "12-19: Navi on demand"],
		["big",        "toast", "12-19: alias of grow"],
		["beef",       "toast", "SHOT feet on the floor after the 12-19 anchor fix?"],
		["haunt",      "toast", "12-19: skulls again after a screen change"],
		["spawn goriya", "toast", ""],
		["swarm",      "toast", ""],
		["ambush 4 30", "ambush", "overworld only: blobs hunt Link (11-08)"],
		["prison",     "prison", "Lane 11-09: exits locked, 3 waves of 3, chat-wide cooldown"],
		["boulder 3",  "boulder", "Lane 11-09: rock wall in front of Link, overworld only"],
		["flute",      "flute",  "Lane 11-09: warp to a visited town; queued off the overworld"],
		["freeze",     "toast", ""],
		["root 3",     "toast", ""],
		["deny all",   "denyall",  ""],
		["stasis",     "toast", ""],
		["ghost",      "toast", ""],
		["crush",      "toast", ""],
		["challenge",  "toast", ""],
		["catslap",    "catslap", "TANGIA knocked around, no damage"],
		["catslap",    "catslapcucco", "chicken first: Lane 11-06 0:35, slap did nothing on a chicken"],
		["catslap",    "catslapcucco2", "TIER-2 chicken first (Lane had his own spell, \"chicken two\")"],
		["flashbang",  "toast", "SHOT TANGIA white flash + smite"],
		["flawless",   "toast", "SHOT MK2 FLAWLESS VICTORY text"],
		["fatality",   "toast", "SHOT LATE MK2 fatality art, nothing drawn over it"],
		["friendship", "toast", "SHOT LATE MK2 friendship art"],
		["help",       "toast", "SHOT help card"]
	];
	return _c;
}

function tws_live() {
	return instance_exists(g) && instance_exists(f) && instance_exists(global.pc)
	    && (g.room_type == "A" || g.room_type == "C")
	    && g.ChangeRoom_timer <= 0 && !g.cutscene && !g.FallScene_timer
	    && g.gui_state == g.gui_state_NONE;
}

function tws_warp(_goto) {
	if (_goto == "OW")
	{
		g.exit_leave = Exit_construct(EXIT_NAME_GAME_START);
		with (g.exit_leave) { goToExitName = Area_OvrwA + hex_str($0000); }
		return true;
	}
	var _ex = -1;
	with (Dev_RmWarper) { Dev_RmWarper_update_1a(_goto); if (ds_list_size(dl_Rm_ExitIDs) > 0) _ex = dl_Rm_ExitIDs[|0]; }
	if (_ex < 0) return false;
	var _name = _goto + hex_str(_ex);
	g.exit_leave = Exit_construct(EXIT_NAME_GAME_START);
	with (g.exit_leave)
	{
		goToExitName = _name;
		goToExitNum  = str_hex(string_copy(goToExitName, RmName_LEN - 1, 2));
		goToRoom     = string_copy(goToExitName, 1, RmName_LEN);
	}
	return true;
}

/// every effect flag / lock / scale a timed verb may leave behind -- "" if clean
function tws_leaks(_b) {
	var _l = "";
	var _flags = ["tw_flip","tw_disco","tw_ice","tw_moon","tw_confuse","tw_confuse_v","tw_ghost","tw_stasis","tw_dark"];
	for (var _i = 0; _i < array_length(_flags); _i++)
	{   if (variable_global_exists(_flags[_i]) && variable_global_get(_flags[_i]) == true) _l += " " + _flags[_i];  }
	if (variable_global_exists("tw_dmg_mult") && global.tw_dmg_mult != 1) _l += " tw_dmg_mult=" + string(global.tw_dmg_mult);
	if (instance_exists(global.pc))
	{
		if (global.pc.tw_scale_mul != 1) _l += " scale=" + string(global.pc.tw_scale_mul);
		if (variable_instance_exists(global.pc, "tw_speed_mul") && global.pc.tw_speed_mul != 1) _l += " speed=" + string(global.pc.tw_speed_mul);
		if (pc_is_cucco() && !_b.cucco) _l += " still-chicken";
	}
	var _all7 = PC_LOCK_JUMP | PC_LOCK_ATK1 | PC_LOCK_ATK2 | PC_LOCK_ATK3 | PC_LOCK_ATK4 | PC_LOCK_SPEL | PC_LOCK_HSPD;
	if (instance_exists(g) && (g.pc_lock & _all7) != (_b.lock & _all7)) _l += " pc_lock=" + string(g.pc_lock) + "(was " + string(_b.lock) + ")";
	var _n = 0;
	for (var _i = 0; _i < array_length(global.tw_active); _i++)
	{   var _e = global.tw_active[_i]; if (!(variable_struct_exists(_e, "keep_on_death") && _e.keep_on_death)) _n++;  }
	if (_n > 0) _l += " active=" + string(_n);
	return _l;
}

function tws_shot(_tag) {
	var _fn = "_tw_selftest_" + string(global.tws_zone_label) + "_" + _tag + ".png";
	screen_save(working_directory + _fn);
	tws_log("   shot: " + _fn);
}

function tws_finish(_why) {
	var _nfail = string_count("FAIL", global.tw_selftest_log);
	tws_log("DONE (" + _why + "): " + string(_nfail) + " FAIL(s)");
	if (instance_exists(g)) { g.dev_invState = 0; g.DevTools_state = global.tws_devtools0; }
	game_end();
}

function tws_active_count() {
	var _n = 0;
	for (var _i = 0; _i < array_length(global.tw_active); _i++)
	{   var _e = global.tw_active[_i]; if (!(variable_struct_exists(_e, "keep_on_death") && _e.keep_on_death)) _n++;  }
	return _n;
}

function tws_go(_phase) {
	global.tws_phase = _phase;
	global.tws_prog  = 0;
	global.tws_t     = 0;
}

function tws_say(_line) {
	twitch_irc_handle_line(":tstchatter!tst@tmi.twitch.tv PRIVMSG #z :!" + _line);
}

/// one raw IRC line from `nick` (mod badge optional) through the real handler -> the toast it produced
function tws_line(_nick, _msg, _mod = false) {
	global.tw_toast = ""; global.tw_toast_timer = 0;
	twitch_irc_handle_line((_mod ? "@badges=moderator/1;mod=1 " : "") + ":" + _nick + "!" + _nick + "@tmi.twitch.tv PRIVMSG #z :" + _msg);
	return string(global.tw_toast);
}

function tws_feat(_name, _ok, _detail) {
	tws_log((_ok ? "PASS" : "FAIL") + "  [feat]  " + _name + "  ->  " + string(_detail));
}

/// read one key back from twitch_config.txt the way twitch_irc_load_config does ("" = absent)
function tws_cfg_read(_key) {
	var _p = working_directory + "twitch_config.txt";
	if (!file_exists(_p)) return "";
	var _fh = file_text_open_read(_p); var _out = "";
	while (!file_text_eof(_fh))
	{
		var _l = tw_trim(file_text_readln(_fh));
		var _eq = string_pos("=", _l);
		if (_eq > 1 && string_lower(tw_trim(string_copy(_l, 1, _eq - 1))) == _key) _out = tw_trim(string_copy(_l, _eq + 1, string_length(_l) - _eq));
	}
	file_text_close(_fh);
	return _out;
}

/// press confirm (A) on the CHAT EXTRAS page through the real update function
function tws_chatx_press_a(_om, _row) {
	with (_om) { ChatX_cursor = _row; timer = 0; timer2 = 0; a_button_pressed = true; Backout_requested = false; OptionsMenu_ChatX_update(); a_button_pressed = false; }
}
/// hold right (+1) or left (-1) one tick on the CHAT EXTRAS page through the real update function
function tws_chatx_press_h(_om, _row, _dir) {
	Input.heldH = (_dir > 0) ? Input.R : Input.L; Input.heldPrev = 0; g.gui_timer2 = 0;
	with (_om) { ChatX_cursor = _row; timer = 0; timer2 = 0; a_button_pressed = false; Backout_requested = false; OptionsMenu_ChatX_update(); }
	Input.heldH = 0;
}

/// 10-14: every CHAT EXTRAS row flips its global AND lands in twitch_config.txt, then is put back
function tws_chatx_tests(_om) {
	tws_log("---- CHAT EXTRAS rows (real update function, file read-back)");
	// the TWITCH page row opens the page, BACK returns to it
	with (_om) { menu_state = menu_state_TWITCH; Twitch_cursor = Twitch.EXTRAS; timer = 0; timer2 = 0; a_button_pressed = true; OptionsMenu_Twitch_update(); a_button_pressed = false; }
	tws_feat("CHAT EXTRAS row on TWITCH opens the page", _om.menu_state == _om.menu_state_CHAT_EXTRAS, "menu_state=" + string(_om.menu_state));
	tws_chatx_press_a(_om, ChatX.BACK);
	tws_feat("BACK on CHAT EXTRAS returns to TWITCH with the cursor on CHAT EXTRAS", _om.menu_state == _om.menu_state_TWITCH && _om.Twitch_cursor == Twitch.EXTRAS, "menu_state=" + string(_om.menu_state) + " cursor=" + string(_om.Twitch_cursor));
	with (_om) menu_state = menu_state_CHAT_EXTRAS;

	tws_helpers_only(_om);
	with (_om) menu_state = menu_state_CHAT_EXTRAS;

	// on/off rows: [row, label, key, getter]
	var _tog = [
		[ChatX.HINT,      "FIRST-USE HINT", "first_use_hint", function() { return global.tw_first_use_hint; }],
		[ChatX.ANNOUNCER, "MK2 ANNOUNCER",  "announcer",      function() { return global.tw_announcer; }],
		[ChatX.BETS,      "CHAT BETS",      "bets",           function() { return global.tw_bets_on; }],
		[ChatX.BOUNTY,    "BOUNTIES",       "bounty",         function() { return global.tw_bounty_on; }],
		[ChatX.HELPCARD,  "HELP CARD",      "help_card",      function() { return global.tw_help_card; }],
		[ChatX.XMAS,      "XMAS MODE",      "xmas",           function() { return global.tw_xmas_on; }],
		[ChatX.YARD,      "GRAVEYARD",      "graveyard",      function() { return global.go_yard; }],
		[ChatX.YARDRISE,  "GRAVES RISE",    "graves_rise",    function() { return global.go_yard_rise; }],
		[ChatX.GRAVES,    "ROOM GRAVES",    "room_graves",    function() { return global.tw_graves; }],
		[ChatX.NEMESIS,   "NEMESIS",        "nemesis",        function() { return global.tw_nemesis_on; }],
		[ChatX.RUNCARD,   "RUN CARD",       "run_card",       function() { return global.tw_run_card; }],
		[ChatX.XMASMUSIC, "XMAS MUSIC",     "xmas_music",     function() { return global.tw_xmas_music; }],
		[ChatX.NAVI,      "NAVI VOICE",     "navi_voice",     function() { return global.tw_navi_voice; }],
		[ChatX.TTS,       "TTS",            "tts",            function() { return global.tts_on; }],
		[ChatX.PRICES,    "COMMAND PRICES", "cmd_prices",     function() { return global.tw_cmd_prices; }],
		[ChatX.INFLIVES,  "INFINITE LIVES", "inf_lives",      function() { return global.tw_inf_lives; }]
	];
	for (var _i = 0; _i < array_length(_tog); _i++)
	{
		var _t = _tog[_i]; var _get = _t[3];
		var _v0 = _get();
		tws_chatx_press_a(_om, _t[0]);
		var _v1 = _get(); var _f1 = tws_cfg_read(_t[2]);
		tws_chatx_press_a(_om, _t[0]);
		var _v2 = _get(); var _f2 = tws_cfg_read(_t[2]);
		tws_feat(_t[1] + ": A flips it, the file follows, A again puts it back",
		         _v1 != _v0 && _v2 == _v0 && _f1 == (_v1 ? "1" : "0") && _f2 == (_v2 ? "1" : "0"),
		         string(_v0) + " -> " + string(_v1) + " (file " + _f1 + ") -> " + string(_v2) + " (file " + _f2 + ")");
	}

	// value rows: [row, label, key, getter, step]
	var _val = [
		[ChatX.ONEUP,     "1UP REMINDER", "oneup_nudge", function() { return global.tw_oneup_nudge_min; }, 1],
		[ChatX.SWARM_CAP, "SWARM CAP",    "swarm_cap",   function() { return global.tw_swarm_cap; },       2],
		[ChatX.TOASTY,    "TOASTY",       "toasty_1in",  function() { return global.tw_toasty_1in; },      1],
		[ChatX.BABALITY,  "BABALITY",     "babality",    function() { return global.tw_babality_pct; },    5],
		[ChatX.MOOD,      "CHAT MOOD",    "chat_mood",   function() { return global.tw_mood_mode; },       1],
		[ChatX.POPUPS,    "POPUPS AT ONCE", "popups",    function() { return global.tw_toast_max; },       1],
		[ChatX.TTS_WHO,   "TTS WHO",      "tts_who",     function() { return global.tts_who; },            1],
		[ChatX.TTS_VOLUME,"TTS VOLUME",   "tts_volume",  function() { return global.tts_volume; },         10]
	];
	for (var _j = 0; _j < array_length(_val); _j++)
	{
		var _r = _val[_j]; var _g = _r[3];
		var _w0 = _g();
		// step away from a clamp edge first so one press in each direction is visible
		if (_r[0] == ChatX.TOASTY && _w0 <= 2) { global.tw_toasty_1in = 10; _w0 = 10; } // 0 and 2 jump over 1 in 1
		var _dir = (_w0 >= 100 || (_r[0] == ChatX.SWARM_CAP && _w0 >= 40) || (_r[0] == ChatX.ONEUP && _w0 >= 30) || (_r[0] == ChatX.TOASTY && _w0 >= 50) || (_r[0] == ChatX.TTS_WHO && _w0 >= 2) || (_r[0] == ChatX.MOOD && _w0 >= 2) || (_r[0] == ChatX.POPUPS && _w0 >= 3)) ? -1 : 1;
		tws_chatx_press_h(_om, _r[0], _dir);
		var _w1 = _g(); var _h1 = tws_cfg_read(_r[2]);
		tws_chatx_press_h(_om, _r[0], -_dir);
		var _w2 = _g(); var _h2 = tws_cfg_read(_r[2]);
		tws_feat(_r[1] + ": one press moves it by " + string(_r[4]) + ", the file follows, the other way puts it back",
		         _w1 == _w0 + _dir * _r[4] && _w2 == _w0 && _h1 == string(_w1) && _h2 == string(_w2),
		         string(_w0) + " -> " + string(_w1) + " (file " + _h1 + ") -> " + string(_w2) + " (file " + _h2 + ")");
	}
	// clamps: TOASTY stays in 0 (off) .. 1 in 50 and never lands on 1 in 1; SWARM CAP floor is 4
	var _tp0 = global.tw_toasty_1in; global.tw_toasty_1in = 50; tws_chatx_press_h(_om, ChatX.TOASTY, 1);
	var _tp_hi = global.tw_toasty_1in; global.tw_toasty_1in = 0; tws_chatx_press_h(_om, ChatX.TOASTY, -1);
	var _tp_lo = global.tw_toasty_1in; global.tw_toasty_1in = 0; tws_chatx_press_h(_om, ChatX.TOASTY, 1);
	var _tp_up = global.tw_toasty_1in; global.tw_toasty_1in = 2; tws_chatx_press_h(_om, ChatX.TOASTY, -1);
	var _tp_dn = global.tw_toasty_1in; global.tw_toasty_1in = _tp0;
	_tp_lo = (_tp_lo == 0 && _tp_up == 2 && _tp_dn == 0) ? 0 : -99;
	var _sc0 = global.tw_swarm_cap; global.tw_swarm_cap = 4; tws_chatx_press_h(_om, ChatX.SWARM_CAP, -1);
	var _sc_lo = global.tw_swarm_cap; global.tw_swarm_cap = _sc0;
	tws_feat("value rows clamp (TOASTY off..1 in 50, skips 1 in 1; SWARM CAP floor 4)", _tp_hi == 50 && _tp_lo == 0 && _sc_lo == 4, "toasty hi=" + string(_tp_hi) + " lo=" + string(_tp_lo) + " swarm lo=" + string(_sc_lo));
	// 12-19 TTS rows: WHO stays 0..2, VOLUME 0..100; VOICE cycles the installed voices and wraps
	var _tw0 = global.tts_who, _tv0 = global.tts_volume;
	global.tts_who = 2;    tws_chatx_press_h(_om, ChatX.TTS_WHO, 1);     var _tw_hi = global.tts_who;
	global.tts_who = 0;    tws_chatx_press_h(_om, ChatX.TTS_WHO, -1);    var _tw_lo = global.tts_who;
	global.tts_volume = 100; tws_chatx_press_h(_om, ChatX.TTS_VOLUME, 1);  var _tv_hi = global.tts_volume;
	global.tts_volume = 0;   tws_chatx_press_h(_om, ChatX.TTS_VOLUME, -1); var _tv_lo = global.tts_volume;
	global.tts_who = _tw0; global.tts_volume = _tv0;
	tws_feat("TTS WHO clamps 0..2, TTS VOLUME clamps 0..100", _tw_hi == 2 && _tw_lo == 0 && _tv_hi == 100 && _tv_lo == 0, "who " + string(_tw_lo) + ".." + string(_tw_hi) + " vol " + string(_tv_lo) + ".." + string(_tv_hi));
	var _vn = tts_voice_count(), _vv0 = global.tts_voice;
	if (_vn <= 0) tws_feat("TTS VOICE (skipped: TTS unavailable or not ready yet)", true, "available=" + string(tts_available()) + " state=" + string(global.tts_state));
	else
	{
		tws_chatx_press_h(_om, ChatX.TTS_VOICE, 1);  var _vv1 = global.tts_voice; var _vf1 = tws_cfg_read("tts_voice"); var _vl1 = tts_voice_label(_vv1);
		tws_chatx_press_h(_om, ChatX.TTS_VOICE, -1); var _vv2 = global.tts_voice; var _vf2 = tws_cfg_read("tts_voice");
		tws_feat("TTS VOICE: right moves to the next installed voice (wraps), the file follows, left puts it back",
		         _vv1 == (_vv0 + 1) mod _vn && _vv2 == _vv0 && _vf1 == string(_vv1) && _vf2 == string(_vv0),
		         string(_vn) + " voice(s): " + string(_vv0) + " -> " + string(_vv1) + " " + _vl1 + " (file " + _vf1 + ") -> " + string(_vv2) + " (file " + _vf2 + ")");
	}
	twitch_config_save(); // leave the file matching the restored globals
	with (_om) { ChatX_cursor = ChatX.BOUNTY; timer = 0; }
}

/// next stage of the "edge" / "erase" runs
function tws_stage(_n) {
	global.tws_es   = _n;
	global.tws_et   = 0;
	global.tws_prog = 0;
}

/// newest toast plate whose title contains `part` -> "TITLE / SUB", or "" when there is none
function tws_plate(_part) {
	if (!variable_global_exists("tw_toasts") || !is_array(global.tw_toasts)) return "";
	for (var _i = array_length(global.tw_toasts) - 1; _i >= 0; _i--)
	{
		var _p = global.tw_toasts[_i];
		if (string_pos(_part, _p.title) > 0) return _p.title + " / " + _p.sub;
	}
	return "";
}

/// harness-forced death, the same three lines the death test uses
function tws_kill() {
	g.dev_invState   = 0;
	g.DevTools_state = global.tws_devtools0;
	adjust_stat(-9999, 0);
	global.pc.is_dead = true;
}

/// first line of a file in the save folder ("" when it is not there)
function tws_file_text(_name) {
	if (!file_exists(_name)) return "";
	var _fh = file_text_open_read(working_directory + _name);
	if (_fh == -1) return "";
	var _s = file_text_read_string(_fh);
	file_text_close(_fh);
	return _s;
}

/// Flag text "erase" (~6 s): the ELIMINATION MODE confirm, worked on the file-select screen.
/// START once arms the slot ("ERASE? START" flashes), a second START inside 0.4 s is a pad
/// bounce and must do nothing, a later START erases. Slot 3's file NAME and file-name prefix
/// are aimed at "_tws_scratch*" files first, so the erase lands on a copy: the real slot,
/// its rando data and its spoiler are never opened. START goes in through the same
/// dev_inject_pause hook the boot autopilot uses; the autopilot itself is switched off the
/// moment the file-select screen is up, so nothing loads a save.
function tws_erase_step() {
	if (!variable_global_exists("tws_es")) { global.tws_es = 0; global.tws_et = 0; }
	if (room != rmB_FileSelect || !instance_exists(FileSelect)) exit; // the autopilot is still getting us off the title screen
	global.autosweep_started = true;
	global.tws_et++;
	var _slot = 3;
	var _scr  = "_tws_scratch_save.txt";
	switch (global.tws_es)
	{
	case 0:
		if (FileSelect.state != FileSelect.State_MAIN) { global.tws_et = 0; break; }
		if (global.tws_et < 60) break;
		tws_log("== ZALiA twitch selftest v" + ZALIA_VERSION + " (" + ZALIA_BUILD_DATE + ") -- erase confirm, file-select screen ==");
		global.tws_zone_label = "erase";
		var _txt = global.dm_save_file_data[? STR_Save + STR_File + hex_str(_slot) + STR_Encoded];
		if (!is_string(_txt) || !get_saved_value(_slot, f.SDNAME_saveCreated, 0))
		{
			tws_log("FAIL  [erase]  slot " + string(_slot) + " holds no save: there is nothing to arm");
			tws_finish("erase only");
			exit;
		}
		var _wh = file_text_open_write(working_directory + _scr);
		file_text_write_string(_wh, _txt);
		file_text_close(_wh);
		f.dl_file_names[| _slot - 1]       = _scr;
		f.dl_FILE_NAME_PREFIX[| _slot - 1] = "_tws_scratch";
		global.tws_er_len = string_length(_txt);
		with (FileSelect) Main_cursor = SAVE_FILE_MAX + 1; // ELIMINATION MODE
		global.dev_inject_pause = true;
		tws_stage(1);
		break;

	case 1:
		if (FileSelect.state == FileSelect.State_ELIMINATE) { tws_stage(10); break; }
		if (global.tws_et > 600) { tws_log("FAIL  [erase]  never reached ELIMINATION MODE (10 s)"); tws_finish("erase only"); exit; }
		break;

	case 10:
		if (global.tws_et < 40) break; // let the screen settle
		with (FileSelect) { Eliminate_cursor = _slot - 1; Eliminate_confirm = 0; }
		global.dev_inject_pause = true;                 // START no. 1
		tws_stage(2);
		break;

	case 2:
		if (global.tws_et == 4)
		{
			tws_feat("START on a slot with a save arms it and erases nothing", FileSelect.Eliminate_confirm == _slot && string_length(tws_file_text(_scr)) == global.tws_er_len,
			         "armed slot=" + string(FileSelect.Eliminate_confirm) + "  file " + string(global.tws_er_len) + " -> " + string(string_length(tws_file_text(_scr))) + " chars");
			global.dev_inject_pause = true;             // START no. 2, about 0.1 s after the first
		}
		if (global.tws_et == 10)
		{
			tws_feat("a second START 0.1 s later (a bouncing pad) does not erase", FileSelect.Eliminate_confirm == _slot && string_length(tws_file_text(_scr)) == global.tws_er_len,
			         "armed slot=" + string(FileSelect.Eliminate_confirm) + "  file still " + string(string_length(tws_file_text(_scr))) + " chars");
		}
		if (global.tws_et == 20 || global.tws_et == 28) tws_shot("armed_" + string(global.tws_et)); // the prompt flashes: one of the two shots has it
		if (global.tws_et == 70) global.dev_inject_pause = true; // START no. 3, a full second after arming
		if (global.tws_et == 78)
		{
			var _after = tws_file_text(_scr);
			tws_feat("START again after 0.4 s erases the slot", FileSelect.Eliminate_confirm == 0 && string_length(_after) < global.tws_er_len && !get_saved_value(_slot, f.SDNAME_saveCreated, 0),
			         "armed slot=" + string(FileSelect.Eliminate_confirm) + "  file " + string(global.tws_er_len) + " -> " + string(string_length(_after)) + " chars: " + string_copy(_after, 1, 60));
			tws_shot("erased");
			// leave nothing behind: the scratch slot the erase landed on, and the real names back
			var _px = f.dl_FILE_NAME_PREFIX[| _slot - 1];
			file_delete(working_directory + _scr);
			file_delete(working_directory + _px + dk_RandoDungeonTilesetData + ".txt");
			file_delete(working_directory + _px + STR_Rando + STR_Data + ".txt");
			file_delete(working_directory + _px + STR_Rando + "_Spoiler" + ".txt");
			f.dl_FILE_NAME_PREFIX[| _slot - 1] = "SaveFile_" + string(_slot);
			f.dl_file_names[| _slot - 1]       = f.dl_FILE_NAME_PREFIX[| _slot - 1] + ".txt";
			tws_finish("erase only");
			exit;
		}
		break;
	}
}

function Dev_TwSelftest_Step() {

	if (!variable_global_exists("tw_selftest") || !global.tw_selftest) return;
	if (!variable_global_exists("tws_phase"))
	{
		global.tws_phase = "boot";  global.tws_t = 0;  global.tws_zi = 0;  global.tws_ci = 0;
		global.tws_zone_label = "start";  global.tws_prog = 0;  global.tws_b = undefined;
		global.tws_cases = [];  global.tws_death_stage = 0;  global.tws_row = "";  global.tws_show_stage = 0;
		global.tws_devtools0 = instance_exists(g) ? g.DevTools_state : false;
		if (!variable_global_exists("tw_selftest_mode")) global.tw_selftest_mode = "";
		// "hud" mode, 12-23: does loading a save forget the number the bar showed last (file_load)? One is left
		// behind here, as an earlier game would leave it, long before the autopilot loads save 1. "boot" below
		// watches for the -1 that file_load must put in its place; tws_hud_step writes the PASS or FAIL.
		global.tws_hud_load_reset = false;
		if (global.tw_selftest_mode == "hud") global.hud_deaths_shown = 0;
		// No real chat during a selftest. tw_irc_enabled is forced off below, but the boot
		// auto-connect (frame 120) had already opened the socket by then: every run logged in
		// to the owner's channel and stayed there, and a live chat's commands would have landed
		// in the middle of the test (seen 2026-10-02: "TWITCH: connected" on the erase run).
		global.tw_irc_autoconnect_done = true;
		file_delete(working_directory + "_tw_selftest_result.log"); // fresh log (an empty open_write left a NUL byte)
	}
	global.tws_t++;
	global.tws_prog++;
	if (global.tws_prog > 3600)
	{
		tws_log("FAIL  STUCK 60s in phase=" + global.tws_phase + " zone=" + global.tws_zone_label + " case=" + string(global.tws_ci));
		tws_finish("watchdog");
		exit;
	}

	// Flag text "erase" never reaches gameplay: it runs on the file-select screen.
	if (global.tw_selftest_mode == "erase") { tws_erase_step(); exit; }

	// keep the harness in charge every frame
	global.tw_enabled             = true;
	global.tw_irc_enabled         = false;
	global.tw_irc_status          = "selftest";
	global.tw_rl                  = (variable_global_exists("tws_rl_on") && global.tws_rl_on); // off, except for the edge run's game-over callout
	global.tw_irc_cooldown_frames = 0;
	var _feat = (global.tws_phase == "feat" || global.tws_phase == "menus" || global.tws_phase == "edge"); // these set the per-chatter cooldown and the points gate themselves
	if (!_feat) global.tw_user_cooldown_frames = 0; // every row is typed by "tstchatter": the 30 s per-chatter cooldown would refuse all but the first
	if (variable_global_exists("tws_cs_x0") && variable_global_exists("tws_cs_maxd") && instance_exists(global.pc))
	{   // catslap: track the peak every frame
		global.tws_cs_maxd = max(global.tws_cs_maxd, abs(global.pc.x - global.tws_cs_x0));
		if (variable_global_exists("tws_cs_f")) { global.tws_cs_f++; if (global.tws_cs_f == 85) global.tws_cs_cucco85 = pc_is_cucco(); }
		if (variable_global_exists("tws_cs_maxh") && variable_instance_exists(global.pc, "hspd")) global.tws_cs_maxh = max(global.tws_cs_maxh, global.pc.hspd);
	}
	global.tw_autosave            = false; // the harness mangles slot 1 (XP cap, forced death): no checkpoints of that, and no pruning the owner's real ones
	if (!_feat) global.tw_points_on = false; // "tstchatter" has 0 pts; with points on every paid verb is refused yet still grades PASS
	if (global.tws_death_stage == 0 || global.tws_death_stage == 3) // every stage but the death test itself
	{
		// PC_take_damage only honours dev_invState while g.DevTools_state is on. Run 1 had it
		// off: chat-spawned enemies killed Link over and over (4 lives -> game over -> STUCK).
		if (instance_exists(g)) { g.DevTools_state = true; g.dev_invState = 2; } // no damage, no knockback
		if (instance_exists(f) && f.hp < 16) adjust_stat(9999, 9999);   // !hurt/!poison bypass PC_take_damage
		// Run 2 stuck here: !smite killed 7 spawned enemies, the XP opened the LEVEL-UP menu, and
		// that menu waits for a button the harness cannot press. Same isolation the co-op test
		// uses (Dev_CoopTest_Step): hold XP under the threshold and close the menu.
		if (instance_exists(f))
		{
			f.xpPending = 0;
			f.xpDrain   = 0;
			if (f.xp >= f.xpNext) f.xp = max(0, f.xpNext - 1);
		}
		if (instance_exists(g) && g.gui_state == g.gui_state_LEVEL_UP)
		{
			g.gui_state = g.gui_state_NONE;
			tws_log("   (harness closed a LEVEL-UP menu)");
		}
	}

	if (tws_fixsmall()) exit; /* 2.1.19 small fixes: own checks, scripts/tws_fixsmall */

	switch (global.tws_phase)
	{
	case "boot":
		if (global.tw_selftest_mode == "hud" && global.hud_deaths_shown < 0) global.tws_hud_load_reset = true; /* file_load forgot the number left behind above */
		if (string_pos("music", global.tw_selftest_mode) == 1) tws_music_watch(); /* 2027-01-01 */
		if (!tws_live()) { global.tws_t = 0; exit; }
		if (global.tws_t < 90) exit;
		global.tw_effect_secs = 2; // short effects: each verb expires quickly, one at a time
		tws_log("== ZALiA twitch selftest v" + ZALIA_VERSION + " (" + ZALIA_BUILD_DATE + ") -- ISOLATED, per zone ==");
		tws_log("tier: dev_avail=" + string(dev_avail()) + " tester=" + string(global.dev_unlock_tester) + " hotkeys=" + string(dev_hotkeys_avail()));
		global.tw_xmas_force = tw_num(tw_config_get("xmas_force", "-1"), -1); /* no boot load of the config in a test: xmas_force=0 in the file = no Christmas dressing */
		if (global.tw_selftest_mode == "menus") tws_go("menus");
		else if (string_pos("music", global.tw_selftest_mode) == 1) tws_go("music"); /* 2027-01-01: MUSIC ORDER */
		else if (global.tw_selftest_mode == "shots") { global.tws_es = 0; global.tws_et = 0; tws_go("shots"); } /* 12-29: GitHub page pictures */
		else if (global.tw_selftest_mode == "hud")   { global.tws_es = 0; global.tws_et = 0; tws_go("hud"); } /* 12-23: the bar's death counter */
		else if (global.tw_selftest_mode == "yard")  { global.tws_es = 0; global.tws_et = 0; tws_go("yard"); } /* 12-24: the game over screen */
		else if (global.tw_selftest_mode == "ending") { global.tws_es = 0; global.tws_et = 0; tws_go("ending"); } /* 12-25 */
		else if (global.tw_selftest_mode == "soak")  { global.tws_es = 0; global.tws_et = 0; tws_go("soak"); } /* 12-25 */
		else if (global.tw_selftest_mode == "life")  { global.tws_es = 0; global.tws_et = 0; tws_go("life"); } /* 12-25 */
		else if (global.tw_selftest_mode == "push")  { global.tws_es = 0; global.tws_et = 0; tws_go("push"); }
		else if (global.tw_selftest_mode == "rooms") { global.tws_es = 0; global.tws_et = 0; tws_go("rooms"); }
		else if (global.tw_selftest_mode == "edge")  { global.tws_es = 0; global.tws_et = 0; tws_go("edge"); }
		else if (global.tw_selftest_mode == "edge2") tws_go("edge2");
		else if (global.tw_selftest_mode == "show")  { global.tws_show_stage = 0; tws_go("show"); } // 12-16: watch the MK round
		else if (global.tw_selftest_mode == "toasty") { global.tws_show_stage = 0; tws_go("show"); } // 12-16: just Toasty, three times
		else tws_go((global.tw_selftest_mode == "feat" || global.tw_selftest_mode == "") ? "feat" : "zone_start");
		break;

	case "music":
		tws_music_step();
		break;

	case "menus":
		// Flag text "menus" (~10 s): screenshots of the options pages v2.1.8 added rows to, the
		// DEATH COUNTER on the HUD, and one real run of RESET ALL SETTINGS. The menu is opened
		// the way update_OptionsMenu opens it; nothing presses a key. RESET writes the prefs and
		// the Twitch config, so selftest_run.ps1 backs both up first and restores them after.
		if (global.tws_t < 30 && !tws_live()) { global.tws_t = 0; exit; }
		var _om = global.OPTIONS_MENU;
		if (global.tws_t == 30)
		{
			tws_log("---- options menu pages + RESET ALL SETTINGS");
			with (_om)
			{
				anim_frame = 0; MainOption = 0; draw_rows_count = 0;
				gui_state_backup = g.gui_state;
				g.gui_state      = g.gui_state_OPTIONS;
				menu_state        = menu_state_MAIN;
				InputConfigState  = InputConfigState_MAIN;
				InputConfigOption = InputConfigOption_RIGHT;
				timer = 0;
				sub_state = sub_state_OPENING1;
			}
		}
		if (global.tws_t == 110) { tws_shot("menu_main");               with (_om) { Other_state = Other_state_MAIN; menu_state = menu_state_OTHER; Other_cursor = Other_DEATH_COUNTER; timer = 0; } }
		if (global.tws_t == 140) { tws_shot("menu_other_deathcounter"); with (_om) Other_cursor = Other_ROOM_NAME; }
		if (global.tws_t == 148) { tws_shot("menu_other_roomname"); tws_menus_room_name(_om); with (_om) Other_cursor = Other_SKULL_REACTS; } /* 12-23: the row under it */
		if (global.tws_t == 155) { tws_shot("menu_other_skullreacts");  tws_menus_skull_reacts(_om); with (_om) Other_cursor = Other_RESET; }
		if (global.tws_t == 170) { tws_shot("menu_other_reset");        with (_om) Other_cursor = Other_BACK; }
		if (global.tws_t == 200) { tws_shot("menu_other_back");         with (_om) { menu_state = menu_state_TWITCH; Twitch_cursor = Twitch.HELPONLY; } }
		if (global.tws_t == 210) { tws_shot("menu_twitch_helpersonly");     with (_om) Twitch_cursor = Twitch.EFFECTS_HUD; }
		if (global.tws_t == 220) { tws_shot("menu_twitch_effecttimers");    with (_om) Twitch_cursor = Twitch.USER_COOLDOWN; }
		if (global.tws_t == 240) { tws_shot("menu_twitch_chattercooldown"); with (_om) Twitch_cursor = Twitch.MOD_BYPASS; }
		// 10-14: CHAT EXTRAS sub-page (the keys that used to be twitch_config.txt-only)
		if (global.tws_t == 260) { tws_shot("menu_twitch_modsskip");        with (_om) { menu_state = menu_state_CHAT_EXTRAS; ChatX_cursor = ChatX.TOASTY; } }
		if (global.tws_t == 275)
		{
			tws_shot("menu_chatextras_toasty");
			var _cx_ok = false; with (_om) _cx_ok = (menu_state == menu_state_CHAT_EXTRAS && ds_grid_width(ChatX_dg) == ChatX.COUNT);
			tws_feat("CHAT EXTRAS page is open with every row", _cx_ok, "ChatX.COUNT=" + string(ChatX.COUNT));
			tws_chatx_tests(_om);
		}
		if (global.tws_t == 290) { tws_shot("menu_chatextras_bounty");      with (_om) ChatX_cursor = ChatX.TTS_VOICE; } /* 12-19: the four TTS rows at the bottom */
		if (global.tws_t == 305) { tws_shot("menu_chatextras_tts");         with (_om) { menu_state = menu_state_MAIN; timer = 0; sub_state = sub_state_CLOSING1; } }
		if (global.tws_t == 380)
		{
			tws_feat("the options menu closed again", g.gui_state == g.gui_state_NONE, "gui_state=" + string(g.gui_state));
			global.dbg_death_counter_show = true;
			global.hud_room_name = true;
		}
		if (global.tws_t == 420)
		{
			tws_shot("hud_deathcounter");
			// knock a few settings off their defaults, on three different objects, then reset
			g.all_bg_black_only            = true;
			g.ScreenShake_user_pref        = false;
			global.tw_effect_secs          = 33;
			global.tw_user_cooldown_frames = 77;
			global.tw_points_on            = false;
			global.tts_on = true; global.tts_who = 0; global.tts_volume = 30; /* 12-19 TTS rows */
			global.hud_skull_reacts = false; /* 12-23 SKULL REACTS: default ON */
			/* hud_room_name is still ON here, from the picture just taken */
			if (instance_exists(Audio)) Audio.snd_vol = 1;
			var _tn0 = variable_global_exists("tw_toasts") ? array_length(global.tw_toasts) : 0;
			var _dm0 = global.DisplayMode; // the DISPLAY page is kept (owner 2026-10-01)
			options_reset_to_defaults();
			tws_feat("RESET ALL SETTINGS leaves the display scaling mode alone", global.DisplayMode == _dm0, "DisplayMode " + string(_dm0) + " -> " + string(global.DisplayMode));
			var _tn1 = variable_global_exists("tw_toasts") ? array_length(global.tw_toasts) : 0;
			var _rok = !g.all_bg_black_only && g.ScreenShake_user_pref && global.tw_effect_secs == 5 && global.tw_user_cooldown_frames == 1800
			        && global.tw_points_on && !global.dbg_death_counter_show && (!instance_exists(Audio) || Audio.snd_vol == Audio.Volume_DEFAULT)
			        && !global.tts_on && global.tts_who == 2 && global.tts_volume == 70 && global.hud_skull_reacts && !global.hud_room_name;
			tws_feat("RESET ALL SETTINGS runs and puts every poked setting back", _rok,
			         "black_bgr=" + string(g.all_bg_black_only) + " shake=" + string(g.ScreenShake_user_pref) + " effect_secs=" + string(global.tw_effect_secs)
			         + " chatter_cd=" + string(global.tw_user_cooldown_frames) + " points=" + string(global.tw_points_on)
			         + " death_counter=" + string(global.dbg_death_counter_show) + " snd_vol=" + (instance_exists(Audio) ? string(Audio.snd_vol) : "-")
			         + " tts=" + string(global.tts_on) + "/" + string(global.tts_who) + "/" + string(global.tts_volume)
			         + " skull_reacts=" + string(global.hud_skull_reacts) + " room_name=" + string(global.hud_room_name));
			tws_feat("the SETTINGS RESET notice was queued (it used to be filed under a toast type that is OFF)", _tn1 > _tn0, "toast plates " + string(_tn0) + " -> " + string(_tn1));
		}
		if (global.tws_t == 470) tws_shot("reset_toast");
		if (global.tws_t == 475) tws_menus_skull_reacts_load(); /* 12-23: after the last picture, it runs the whole load_game_pref() */
		if (global.tws_t >= 480) { tws_finish("menus only"); exit; }
		break;

	case "yard":
		tws_yard_step(); /* 12-24: the graveyard on the game over screen */
		break;

	case "ending":
		tws_ending_step(); /* 12-25: the real ending up to the credits, with its cards */
		break;

	case "soak":
		tws_soak_step(); /* 12-25: random chat on top of itself, with real deaths */
		break;

	case "rooms":
		tws_rooms_step();
		break;

	case "push":
		tws_push_step();
		break;

	case "life":
		tws_life_step(); /* 12-25: twitch_runlife + the popup queue */
		break;

	case "hud":
		tws_hud_step(); /* 12-23: the death counter's slot on the top bar -- its own function, at the end of this file */
		break;

	case "show":
		// 12-16 owner: "i need to see the built and tested stuff". Flag text "show": the 12-09 MK round
		// on screen, each piece held long enough to watch, a caption toast naming it. Not a grading pass
		// (feat does that); every step logs PASS when it ran. Ends on the GAME OVER screen with a death
		// joke forced, then quits. ~55 s.
		if (global.tws_show_stage == 0)
		{   // a side-scroll room: cameos and a real death need one (the overworld ignores is_dead)
			if (!tws_live()) exit;
			tw_effects_clear_all(false, false);
			global.tws_zone_label = "show";
			// owner 12-16: a lit room, so the hat can be judged. The save loads into _WestA_00 (lit); warp only if we are not on a side-scroll screen.
			if (g.room_type != "A") tws_warp("_WestA_00");
			global.tws_show_stage = (global.tw_selftest_mode == "toasty") ? 30 : 1;
			tws_go("show");
			exit;
		}
		if (global.tws_show_stage == 1)
		{
			if (!tws_live() || g.room_type != "A") { global.tws_t = 0; exit; }
			if (global.tws_t == 90)
			{
				tws_log("---- show: the 12-09 MK round in " + g.rm_name);
				tw_toast_push("SHOW 1 OF 5: MK ARCADE MUSIC", "!MUSIC DEADPOOL", "info", "game");
				var _tm = tws_line("tstchatter", "!music deadpool");
				tws_log((string_pos("not found", _tm) > 0 || _tm == "" ? "FAIL" : "PASS") + "  [show]  MK track via !music  ->  " + _tm);
			}
			if (global.tws_t == 690)
			{
				tw_toast_push("SHOW 2 OF 5: VS SCREEN", "", "info", "game");
				global.tws_show_vs0 = global.tw_vs_screen; global.tw_vs_screen = true;
				global.tw_last_boss = "Horsehead01"; tw_vs_start();
				tws_log((global.tw_vs_timer > 0 ? "PASS" : "FAIL") + "  [show]  VS banner 1  ->  LINK VS " + string(global.tw_vs_name));
			}
			if (global.tws_t == 840)
			{
				global.tw_last_boss = "Thunderbird01"; tw_vs_start();
				tws_log((global.tw_vs_timer > 0 ? "PASS" : "FAIL") + "  [show]  VS banner 2  ->  LINK VS " + string(global.tw_vs_name));
				global.tw_vs_screen = global.tws_show_vs0;
			}
			if (global.tws_t == 1000)
			{
				tw_toast_push("SHOW 3 OF 5: KAHN HECKLES", "A HIT TAUNT, THEN A DEATH TAUNT", "info", "game");
				global.tws_show_k0 = global.tw_kahn; global.tw_kahn = true;
				global.tw_boss_seen = true; global.tw_kahn_cd = 0; global.tw_kahn_fight_n = 0; global.tw_kahn_last = "";
				repeat (80) { if (global.tw_kahn_last != "") break; tw_kahn_heckle("hit"); }
				tws_log((global.tw_kahn_last != "" ? "PASS" : "FAIL") + "  [show]  Kahn hit taunt  ->  " + string(global.tw_kahn_last));
			}
			if (global.tws_t == 1240)
			{
				global.tw_kahn_last = "";
				repeat (80) { if (global.tw_kahn_last != "") break; global.tw_kahn_death_said = false; tw_kahn_heckle("death"); }
				tws_log((global.tw_kahn_last != "" ? "PASS" : "FAIL") + "  [show]  Kahn death taunt  ->  " + string(global.tw_kahn_last));
				global.tw_kahn_death_said = false; global.tw_kahn_last = ""; global.tw_boss_seen = false; global.tw_kahn_cd = 0; global.tw_kahn_fight_n = 0;
				global.tw_kahn = global.tws_show_k0;
			}
			if (global.tws_t == 1480)
			{
				tw_toast_push("SHOW 4 OF 5: CAMEO MOBS", "MEDUSA HEAD (CASTLEVANIA) + MET (MEGA MAN)", "info", "game");
				var _m1 = tw_cameo_spawn("cv"), _m2 = tw_cameo_spawn("mm", true); /* 12-29: live Mets only take over a room Octorok; the test may have none */
				tws_log((instance_exists(_m1) && instance_exists(_m2) ? "PASS" : "FAIL") + "  [show]  cameos spawned  ->  medusa=" + string(_m1) + " met=" + string(_m2));
			}
			if (global.tws_t == 1780) { tw_cameo_spawn("cv"); tw_cameo_spawn("mm"); } // a second pass as the first Medusa leaves
			if (global.tws_t == 2200)
			{
				with (Enemy) { if (variable_instance_exists(id, "tw_cameo")) instance_destroy(); }
				global.tw_cameo_room_n = 0;
				global.tws_show_stage = 15; tws_go("show"); // -> XMAS segment (its own watchdog window)
			}
			exit;
		}
		if (global.tws_show_stage == 30)
		{   // 12-16 "toasty" mode: the owner kept missing the corner pop while typing -> three in a row, nothing else
			if (!tws_live() || g.room_type != "A") { global.tws_t = 0; exit; }
			if (global.tws_t == 1)
			{
				global.tw_xmas_on = true; global.tw_xmas_force = 1; global.tw_splash_enabled = true; global.tw_toasty_force = true;
				tw_toast_push("TOASTY x3", "BOTTOM RIGHT, EVERY 6 SECONDS", "info", "game");
				global.tws_po_toasty = global.tw_points_on; global.tw_points_on = false; // the songs below are chat lines
			}
			if (global.tws_t == 120 || global.tws_t == 480 || global.tws_t == 840)
			{
				tw_toasty_pop();
				var _hasc = (variable_global_exists("tw_splash_corner") && global.tw_splash_corner);
				for (var _qi = 0; _qi < array_length(global.tw_splash_queue); _qi++) { var _qe = global.tw_splash_queue[_qi]; if (is_struct(_qe) && variable_struct_exists(_qe, "corner") && _qe.corner) _hasc = true; }
				tws_log((_hasc ? "PASS" : "FAIL") + "  [toasty]  Toasty queued  ->  t=" + string(global.tws_t));
			}
			if (global.tws_t == 180) tws_shot("toasty_a"); // frames for the release post: bracket the corner pop
			if (global.tws_t == 210) tws_shot("toasty_b");
			if (global.tws_t == 240) tws_shot("toasty_c");
			if (global.tws_t == 900) { tw_sleigh_start(false); tws_line("tstchatter", "!music metalxmas"); } // Santa over the lit room + a metal carol (owner: "play them in the test")
			if (global.tws_t == 1050) tws_shot("sleigh");
			if (global.tws_t == 1200) { global.tw_xmas_force = -1; global.tw_points_on = global.tws_po_toasty; tws_finish("toasty x3 done"); }
			exit;
		}
		if (global.tws_show_stage == 15)
		{   // 12-16 XMAS bundle: forced in season for the rest of the run (the game over hat too)
			if (!tws_live() || g.room_type != "A") { global.tws_t = 0; exit; }
			if (global.tws_t == 1)
			{
				global.tw_xmas_on = true; global.tw_xmas_force = 1; global.tw_points_on = false; global.tw_snow_force = true; // snow here too (not a town)
				global.tw_cameo_room_n = 3; global.tw_cameo_timer = -1; // no timer-spawned Santa Moblin on top of the coal one (owner 12-16: "a shadow on top of the hat")
				tw_toast_push("SHOW 5 OF 6: XMAS MODE", "SNOW, HATS, SNOWBALLS, PRESENTS", "info", "game");
				tws_line("tstchatter", "!music merrychristmas"); // Daze "Merry Christmas": the season track, audible in the show (owner 12-17)
				tws_log((tw_xmas() ? "PASS" : "FAIL") + "  [show]  XMAS forced on  ->  " + string(tw_xmas()));
			}
			if (global.tws_t == 30)  { global.tw_sleigh_cd = 0; var _ts = tws_line("tstchatter", "!sleigh"); tws_log((string_pos("HO HO HO", _ts) > 0 ? "PASS" : "FAIL") + "  [show]  !sleigh  ->  " + _ts); }
			if (global.tws_t == 60)  { global.tw_last_boss = "Horsehead01"; tw_vs_start(); } // the band with a hat on the boss name
			if (global.tws_t == 180) { var _t1 = tws_line("tstchatter", "!present");      tws_log((string_pos("PRESENT", _t1) > 0 ? "PASS" : "FAIL") + "  [show]  !present 1  ->  " + _t1); }
			if (global.tws_t == 300) { var _t2 = tws_line("tstchatter", "!present");      tws_log((string_pos("PRESENT", _t2) > 0 ? "PASS" : "FAIL") + "  [show]  !present 2  ->  " + _t2); }
			if (global.tws_t == 420) { var _t3 = tws_line("tstchatter", "!present coal"); tws_log((string_pos("COAL", _t3) > 0 ? "PASS" : "FAIL") + "  [show]  !present coal  ->  " + _t3); }
			if (global.tws_t == 480 || global.tws_t == 540 || global.tws_t == 600)
			{   // three snowballs across the screen
				var _sf = (global.pc.xScale < 0) ? -1 : 1;
				var _sb = GameObject_create(global.pc.xl + 12 * _sf, global.pc.yt - 8, SwordBeam, 1);
				if (instance_exists(_sb)) { _sb.xScale = _sf; if (variable_instance_exists(_sb, "hspd")) _sb.hspd = abs(_sb.hspd) * _sf; }
				if (global.tws_t == 480) tws_log((instance_exists(_sb) && _sb.sprite == asset_get_index("spr_xmas_snowball") ? "PASS" : "FAIL") + "  [show]  snowball beam  ->  " + (instance_exists(_sb) ? sprite_get_name(_sb.sprite) : "none"));
			}
			if (global.tws_t == 660) tws_shot("xmas");
			if (global.tws_t == 720) tw_toasty_pop(); // Toasty in a hat, on its own (12-17)
			if (global.tws_t == 1080)
			{
				with (Enemy) { if (variable_instance_exists(id, "tw_cameo")) instance_destroy(); }
				tw_toast_push("SHOW 6 OF 6: DEATH JOKES", "THE DEATH PLATE, THEN THE GAME OVER LINE", "info", "game");
			}
			if (global.tws_t == 1200)
			{
				var _dj = tw_death_joke_line();
				tw_toast_push(_dj, "", "warn", "game");
				tws_log("PASS  [show]  death plate  ->  " + _dj);
			}
			if (global.tws_t == 1500)
			{   // last life + a forced joke line: the death lands on GAME OVER
				tw_effects_clear_all(false, false);
				global.tw_death_joke_force = true;
				global.pc_lives = 1;
				g.dev_invState   = 0;
				g.DevTools_state = global.tws_devtools0;
				adjust_stat(-9999, 0);
				global.pc.is_dead = true;
				global.tws_show_stage = 2;
				tws_go("show");
			}
			exit;
		}
		if (global.tws_show_stage == 2 && variable_global_exists("tws_go_shot") && global.tws_go_shot > 0 && instance_exists(GameOverScreen))
		{   if (--global.tws_go_shot == 0) tws_shot("gameover");  }
		if (global.tws_show_stage == 2)
		{
			if (instance_exists(GameOverScreen))
			{
				global.tws_show_go_t = (variable_global_exists("tws_show_go_t") ? global.tws_show_go_t : 0) + 1;
				if (global.tws_show_go_t == 30)
				{
					var _l2 = "";
					with (GameOverScreen) { _l2 = TEXT_LINE2; break; }
					tws_log((_l2 != "RETURN OF GANON" ? "PASS" : "FAIL") + "  [show]  GAME OVER line  ->  " + _l2);
					global.tws_go_shot = 30; // 12-16: a frame of the silhouette hat on Ganon once the screen has drawn
				}
				if (global.tws_show_go_t >= 420) { global.tw_death_joke_force = false; tws_finish("show"); }
				exit;
			}
			// the GAME OVER screen moves on to CONTINUE/SAVE by itself after ~5 s: once it was seen, that is the end
			if (variable_global_exists("tws_show_go_t") && global.tws_show_go_t > 0) { global.tw_death_joke_force = false; tws_finish("show"); exit; }
			if (global.tws_t > 1500) { tws_log("FAIL  [show]  never reached GAME OVER (25 s)"); tws_finish("show"); }
			exit;
		}
		break;

	case "feat":
		// What the verb matrix cannot grade by "did a toast appear": billing, both cooldowns,
		// the ignore list, a vote from start to winner, the !hurt floor, real durations. Every
		// line goes in as a raw IRC line (tws_line), so the tag parser, the ignore gate, the
		// ballot reader and the points check all run exactly as they do for a live chat.
		// Flag text "feat" runs this alone (~15 s); the full run does it first.
		if (global.tws_t < 30 && !tws_live()) { global.tws_t = 0; exit; }
		if (variable_global_exists("tw_points_frame")) global.tw_points_saved = global.tw_points_frame; // no points.txt write while test chatters are in the map
		if (global.tws_t == 30)
		{
			tws_log("---- v2.1.8 feature checks in " + g.rm_name);
			global.tws_feat0 = {
				dirty    : (variable_global_exists("tw_points_dirty") && global.tw_points_dirty),
				ign_file : file_exists("ignored.txt"),
				mod_byp  : (!variable_global_exists("tw_mod_bypass") || global.tw_mod_bypass)
			};
			global.tw_points_on = false;
			global.tw_user_cooldown_frames = 0;
			var _t, _t2;

			_t = tws_line("tstchatter", "!ver");      tws_feat("!ver",   string_pos(ZALIA_VERSION, _t) > 0, _t);
			_t = tws_line("tstchatter", "!build");    tws_feat("!build", string_pos(ZALIA_VERSION, _t) > 0, _t);
			_t = tws_line("tstchatter", "!gorilla");  tws_feat("!gorilla spawns a goriya", string_pos("goriya", string_lower(_t)) > 0, _t);
			_t = tws_line("tstchatter", "!kills");    tws_feat("!kills answers", _t != "", _t);
			_t = tws_line("tstchatter", "!top");      tws_feat("!top answers",   _t != "", _t);

			// !hurt can never kill, and a refused command earns no kill credit
			f.hp = 2;
			_t = tws_line("tstchatter", "!hurt 8");
			tws_feat("!hurt 8 at 2 HP stops at 1 HP", f.hp == 1 && !global.pc.is_dead, "hp 2 -> " + string(f.hp));
			global.tw_last_hurter = "";
			_t = tws_line("tstchatter", "!hurt");
			tws_feat("a refused !hurt (already 1 HP) earns no kill credit", f.hp == 1 && global.tw_last_hurter == "", "hurter='" + string(global.tw_last_hurter) + "'   " + _t);
			adjust_stat(9999, 9999);

			// "!deny jump 10": the number is seconds
			_t = tws_line("tstchatter", "!deny jump 10");
			var _dn = array_length(global.tw_active);
			var _de = (_dn > 0) ? global.tw_active[_dn - 1] : undefined;
			var _dok = is_struct(_de) && variable_struct_exists(_de, "deny") && _de.bits == PC_LOCK_JUMP && _de.frames >= 590 && _de.frames <= 600;
			tws_feat("!deny jump 10 locks jump for 10 s", _dok, (is_struct(_de) && variable_struct_exists(_de, "frames") ? "frames=" + string(_de.frames) : "no entry") + "   " + _t);
			tws_line("tstchatter", "!undeny");

			// !invuln is in SECONDS (the timer only ticks once every timer_b period)
			global.pc.iframes_timer = 0;
			_t = tws_line("tstchatter", "!invuln 5");
			var _per = g.timer_b_DURATION1 + 1;
			tws_feat("!invuln 5 gives 5 s, not 105 s", global.pc.iframes_timer == ceil(300 / _per),
			         "iframes_timer=" + string(global.pc.iframes_timer) + " ticks x " + string(_per) + " frames = " + string(global.pc.iframes_timer * _per / 60) + " s");
			global.pc.iframes_timer = 0;

			// per-chatter cooldown, and mods skipping it
			global.tw_user_cooldown_frames = 1800;
			global.tw_mod_bypass = true;
			_t  = tws_line("tstcd", "!shake");
			_t2 = tws_line("tstcd", "!shake");
			tws_feat("per-chatter cooldown refuses a second command", string_pos("tstcd -> shake", string_lower(_t)) > 0 && string_pos("WAIT ", _t2) > 0, _t + "  /  " + _t2);
			tws_line("tstmod", "!shake", true);
			_t2 = tws_line("tstmod", "!shake", true);
			tws_feat("a mod skips the cooldown", _t2 != "" && string_pos("cooldown", _t2) == 0, _t2);
			global.tw_user_cooldown_frames = 0;
			global.tw_mod_bypass = global.tws_feat0.mod_byp;

			// 12-19 HOME BUILD (scripts/home_report): !bug and report files. No network here: the
			// simulated key leaves global.home_report_url EMPTY, so home_report_tick never posts,
			// and the one report written is read back and deleted in this same frame.
			var _hb0 = global.home_build, _hu0 = global.home_report_url;
			var _hn0 = home_report_count();
			var _hd0 = directory_exists(home_report_dir());
			if (!file_exists(working_directory + "home_config.txt"))
			{
				_t = tws_line("tstbug", "!bug public copy test");
				tws_feat("no home_config.txt: home_build off and !bug queues nothing, says nothing", !global.home_build && home_report_count() == _hn0 && _t == "",
				         "home_build=" + string(global.home_build) + " reports " + string(_hn0) + " -> " + string(home_report_count()) + " toast='" + _t + "'");
			}
			else tws_feat("no home_config.txt: home_build off (skipped, this box HAS a key file)", true, "home_build=" + string(global.home_build));
			var _kp = working_directory + "_tws_home_config.txt";
			var _kf = file_text_open_write(_kp);
			file_text_write_string(_kf, "# test key"); file_text_writeln(_kf);
			file_text_write_string(_kf, " report_webhook = tws-dummy-key "); file_text_writeln(_kf);
			file_text_close(_kf);
			var _ku = home_config_read(_kp);
			file_delete(_kp);
			tws_feat("key file parser reads report_webhook", _ku == "tws-dummy-key" && home_config_read(_kp) == "", "'" + _ku + "'");
			global.home_build = true; global.home_report_url = "";
			ds_map_delete(global.home_bug_last, "tstbug");
			global.home_last_report = "";
			_t = tws_line("tstbug", "!bug the bridge ate my sword");
			var _rf = global.home_last_report;
			var _rt = "";
			if (_rf != "" && file_exists(_rf)) { var _rb = buffer_load(_rf); if (_rb >= 0) { _rt = buffer_read(_rb, buffer_text); buffer_delete(_rb); } }
			tws_feat("simulated key: !bug writes a report with the text, the viewer, the room and recent commands",
			         string_pos("the bridge ate my sword", _rt) > 0 && string_pos("tstbug", _rt) > 0 && string_pos(string(g.rm_name), _rt) > 0
			      && string_pos(ZALIA_VERSION, _rt) > 0 && string_pos("!shake", _rt) > 0,
			         _t + "  |  " + string_replace_all(string_replace_all(string_copy(_rt, 1, 300), "\r", ""), "\n", " / "));
			_t2 = tws_line("tstbug", "!bug again");
			tws_feat("!bug per-viewer cooldown", global.home_last_report == _rf && string_pos("again in", _t2) > 0, _t2);
			if (_rf != "" && file_exists(_rf)) file_delete(_rf);
			ds_map_delete(global.home_bug_last, "tstbug");
			global.home_build = _hb0; global.home_report_url = _hu0;
			if (!_hd0 && home_report_count() == 0 && directory_exists(home_report_dir())) directory_destroy(home_report_dir()); /* leave no empty reports/ behind */
			tws_feat("report folder left as it was", home_report_count() == _hn0, string(_hn0) + " -> " + string(home_report_count()));

			// ignore list: mods only, drops the chatter everywhere, reversible
			_t = tws_line("tstcd", "!ignore tstvic");
			tws_feat("!ignore from a non-mod is refused", string_pos("mods only", _t) > 0 && !tw_ignore_has("tstvic"), _t);
			_t  = tws_line("tstmod", "!ignore tstvic", true);
			_t2 = tws_line("tstvic", "!shake");
			tws_feat("an ignored chatter's command is dropped", tw_ignore_has("tstvic") && _t2 == "", _t + "  /  victim got '" + _t2 + "'");
			_t  = tws_line("tstmod", "!unignore tstvic", true);
			_t2 = tws_line("tstvic", "!shake");
			tws_feat("!unignore lets them back in", !tw_ignore_has("tstvic") && _t2 != "", _t + "  /  victim got '" + _t2 + "'");
			/* 12-19 (12-18 VOD 1:11): self-ignored may lift it themselves; ignored by a mod may not */
			tws_line("tstmod", "!ignore tstvic", true);
			tws_line("tstvic", "!unignore");
			tws_feat("ignored by a mod: their own !unignore does nothing", tw_ignore_has("tstvic"), "");
			tws_line("tstmod", "!unignore tstvic", true);
			_t = tws_line("tstmod", "!ignore tstmod", true);
			var _selfin = tw_ignore_has("tstmod") && tw_ignore_is_self("tstmod");
			tws_line("tstmod", "!unignore", true);
			tws_feat("ignored themselves: their own !unignore brings them back", _selfin && !tw_ignore_has("tstmod"), _t);
			if (!global.tws_feat0.ign_file && tw_ignore_count() == 0 && file_exists("ignored.txt")) file_delete("ignored.txt"); // leave the save folder as it was

			// points: a broke viewer buys nothing directly. A vote is FREE to start and its
			// winner is free (owner's ruling 2026-10-01) -- checked so nobody "fixes" it again.
			global.tw_points_on = true;
			_t = tws_line("tstpoor", "!smite");
			tws_feat("a broke viewer cannot buy !smite", string_pos("needs", _t) > 0, _t);
			tw_points_add("tstrich", 100);
			_t = tws_line("tstrich", "!vote dark flip 10");
			var _bal = tw_points_get("tstrich");
			tws_feat("starting a vote is free", tw_vote_active() && _bal == 100 + 1, "100 pts +1 for the message -> " + string(_bal) + "   " + _t);
			tws_line("tstvic",  "2");
			tws_line("tstcd",   "flip");
			tws_line("tstpoor", "!dark");
			tws_feat("ballots  2 / flip / !dark  count 1-2", tw_vote_active() && global.tw_vote.na == 1 && global.tw_vote.nb == 2, tw_vote_line());

			// a swarm typed while the screen is busy is queued -- and paid for when it is queued
			var _cut0 = g.cutscene;
			var _bal0 = tw_points_get("tstrich");
			g.cutscene = true;
			_t = tws_line("tstrich", "!swarm 3");
			g.cutscene = _cut0;
			var _qn = (variable_global_exists("tw_swarm_queue") && is_array(global.tw_swarm_queue)) ? array_length(global.tw_swarm_queue) : -1;
			tws_feat("a queued !swarm is charged when queued (25)", _qn == 1 && tw_points_get("tstrich") == _bal0 + 1 - 25,
			         "queue=" + string(_qn) + "  balance " + string(_bal0) + " +1 for the message -> " + string(tw_points_get("tstrich")) + "   " + _t);
			global.tw_swarm_queue = [];
			global.tws_feat0.bal_after_swarm = tw_points_get("tstrich");
			global.tw_last_hurter = "";
		}
		if (global.tws_t == 100)
		{
			// 10-24: HELP CARD row (off by default since the card blocked Lane's screen). Off = a
			// toast and no card; on = the page as before.
			global.tw_help_card = false; global.tw_help_timer = 0;
			var _t0 = tws_line("tstchatter", "!help hurt");
			tws_feat("!help with HELP CARD off is a one-line toast, no card", global.tw_help_timer == 0 && string_pos("pinned", string(global.tw_toast)) > 0,
			         "help timer=" + string(global.tw_help_timer) + "  toast=" + string(global.tw_toast) + "   " + _t0);
			global.tw_help_card = true;
			tws_line("tstchatter", "!help hurt");
			tws_feat("!help hurt puts a page up (HELP CARD on)", global.tw_help_timer > 0, "help timer=" + string(global.tw_help_timer));
		}
		if (global.tws_t == 140) tws_shot("help_hurt");
		if (global.tws_t == 150) tws_line("tstchatter", "!help mods");
		if (global.tws_t == 190) tws_shot("help_mods");
		if (global.tws_t == 200) { global.tw_help_timer = 0; global.tw_help_card = false; }
		// 12-09 MK round: VS SCREEN banner (no boss on a town screen, so the banner is started by hand),
		// the row's off switch, and the DEATH JOKES line fitting the 32-column game over screen.
		if (global.tws_t == 205)
		{
			var _vs0 = global.tw_vs_screen;
			global.tw_vs_screen = false; global.tw_vs_timer = 0; tw_vs_start();
			tws_feat("VS SCREEN off: no banner", global.tw_vs_timer == 0, "timer=" + string(global.tw_vs_timer));
			global.tw_vs_screen = true; tw_vs_start();
			tws_feat("VS SCREEN on: banner up with a boss name", global.tw_vs_timer == TW_VS_FRAMES && string_length(global.tw_vs_name) > 0, "timer=" + string(global.tw_vs_timer) + " name=" + string(global.tw_vs_name));
			global.tw_vs_screen = _vs0;
			var _dj_ok = true, _dj_bad = "";
			repeat (200) { var _dj = tw_death_joke_line(); if (string_length(_dj) > 30 || tw_font_clean(_dj, "") != _dj) { _dj_ok = false; _dj_bad = _dj; } }
			tws_feat("DEATH JOKES lines fit the screen and the sprite font", _dj_ok, "bad='" + _dj_bad + "'");
			tws_joke_lines();
			var _k0 = global.tw_kahn; global.tw_kahn = false; global.tw_kahn_last = ""; global.tw_kahn_death_said = false;
			tw_kahn_heckle("death");
			tws_feat("KAHN HECKLES off: the death taunt is not spent", !global.tw_kahn_death_said && global.tw_kahn_last == "", "said=" + string(global.tw_kahn_death_said));
			global.tw_kahn = true; global.tw_kahn_death_said = false; global.tw_kahn_last = "";
			var _kn = 0; repeat (40) { global.tw_kahn_death_said = false; tw_kahn_heckle("death"); if (global.tw_kahn_last != "") _kn++; }
			tws_feat("KAHN HECKLES on: a death taunt plays from the imported samples (1 in 2 roll, 40 tries)", _kn > 0 && asset_get_index(global.tw_kahn_last) >= 0, "last=" + string(global.tw_kahn_last));
			var _kp = TW_KAHN_DEATH; for (var _ki = 0; _ki < array_length(_kp); _ki++) { var _ka = asset_get_index(_kp[_ki]); if (_ka >= 0) audio_stop_sound(_ka); }
			global.tw_kahn_death_said = false; global.tw_kahn_last = "";
			global.tw_kahn = _k0;
		}
		if (global.tws_t == 240) tws_shot("vs_banner");
		// 12-09 CAMEO MOBS: the track-name rule, then one of each spawned by hand (the timer path needs minutes)
		if (global.tws_t == 250)
		{
			var _np0 = variable_global_exists("tw_np_last") ? global.tw_np_last : "";
			var _xs0 = global.tw_xmas_force; global.tw_xmas_force = 0; // out of season: in December a plain track picks the Santa Moblin
			var _c1 = tw_cameo_set("mus_CV3_MadForest");
			var _met0 = variable_global_exists("tw_cameo_met") ? global.tw_cameo_met : false;
			global.tw_cameo_met = true;
			var _c2 = tw_cameo_set("mus_Mega_Man_2_Heat_Man_Stage");
			global.tw_cameo_met = false;                        var _c2off = tw_cameo_set("mus_Mega_Man_2_Heat_Man_Stage");
			global.tw_cameo_met = true;
			/* 12-19 (12-18 VOD: Mets under Castlevania music): a stale "last announced" name must lose to the track that is playing */
			var _clive = (instance_exists(Audio) && Audio.mus_rm_inst && audio_is_playing(Audio.mus_rm_inst)) ? audio_get_name(Audio.mus_rm_inst) : "";
			global.tw_np_last = "mus_Mega_Man_2_Heat_Man_Stage"; var _c4 = tw_cameo_set();
			if (_clive != "" && string_pos("mus_M", _clive) != 1) tws_feat("CAMEO MOBS: the set follows the track that is PLAYING, not the last one announced", _c4 != "mm", "playing=" + _clive + " set='" + _c4 + "'");
			global.tw_cameo_met = _met0;
			var _c3 = tw_cameo_set("mus_MK2_DeadPool");
			global.tw_np_last = _np0; global.tw_xmas_force = _xs0;
			tws_feat("CAMEO MOBS: Castlevania / Mega Man / other tracks pick cv / mm / nothing", _c1 == "cv" && _c2 == "mm" && _c3 == "", _c1 + " " + _c2 + " '" + _c3 + "'");
			tws_feat("CAMEO MOBS: cameo_met=0 parks the Met (a Mega Man track picks nothing); default is on (owner 12-16)", _c2off == "" && _met0, "'" + _c2off + "' default=" + string(_met0));
			var _m1 = tw_cameo_spawn("cv"), _m2 = tw_cameo_spawn("mm", true); /* 12-29: live Mets only take over a room Octorok; the test may have none */
			tws_feat("CAMEO MOBS: a Medusa Head is a Ra and a Met is an Octorok, both with the cameo draw",
			         instance_exists(_m1) && _m1.object_index == Ra__A && _m1.tw_cameo == "medusa" && instance_exists(_m2) && _m2.object_index == Octorok01 && _m2.tw_cameo == "met"
			         && asset_get_index("spr_cameo_medusa1") >= 0 && asset_get_index("spr_cameo_met3") >= 0, "m1=" + string(_m1) + " m2=" + string(_m2));
			global.tw_cameo_room_n = 0;
		}
		if (global.tws_t == 285) tws_shot("cameo_mobs");
		if (global.tws_t == 290) { with (Enemy) { if (variable_instance_exists(id, "tw_cameo")) instance_destroy(); } }
		// 12-16 XMAS bundle: the gate, !present (an item and the coal Moblin), the snowball beam, the sprites
		if (global.tws_t == 292)
		{
			var _xf0 = global.tw_xmas_force, _xo0 = global.tw_xmas_on, _xp0 = global.tw_points_on; global.tw_points_on = false;
			global.tw_xmas_on = true; global.tw_xmas_force = 0; var _x0 = tw_xmas(); global.tw_xmas_force = 1; var _x1 = tw_xmas(); global.tw_xmas_on = false; var _x2 = tw_xmas();
			tws_feat("XMAS: xmas_force=0 is off, =1 is on, the XMAS MODE row off wins", !_x0 && _x1 && !_x2, string(_x0) + " " + string(_x1) + " " + string(_x2));
			global.tw_xmas_on = true; global.tw_xmas_force = 0;
			var _tx = tws_line("tstchatter", "!present");
			tws_feat("!present outside the season is refused", string_pos("Dec 1 to Jan 6", _tx) > 0, _tx);
			global.tw_xmas_force = 1;
			var _tp = tws_line("tstchatter", "!present");
			var _pn = 0; with (all) { if (variable_instance_exists(id, "tw_present") && tw_present > 0) _pn++; }
			tws_feat("!present in season drops a wrapped box (an item or the coal Moblin under the present draw)", _pn >= 1 && string_pos("PRESENT", _tp) > 0, _tp + "  boxes=" + string(_pn));
			var _tc = tws_line("tstchatter", "!present coal");
			var _sm = noone; with (MoblA) { if (variable_instance_exists(id, "tw_cameo") && tw_cameo == "santa") _sm = id; }
			tws_feat("!present coal spawns a Santa Moblin (a Moblin with the hat draw)", _sm != noone && string_pos("COAL", _tc) > 0, _tc);
			global.tws_santa = _sm;
			var _sb = GameObject_create(global.pc.xl, global.pc.yt - 8, SwordBeam, 1);
			tws_feat("XMAS: a sword beam is a snowball", instance_exists(_sb) && _sb.sprite == asset_get_index("spr_xmas_snowball"), "spr=" + (instance_exists(_sb) ? sprite_get_name(_sb.sprite) : "none"));
			if (instance_exists(_sb)) instance_destroy(_sb);
			tws_present_spots();
			tws_feat("XMAS: hat / snowball / present sprites are in the build", asset_get_index("spr_xmas_hat") >= 0 && asset_get_index("spr_xmas_snowball") >= 0 && asset_get_index("spr_xmas_present") >= 0, "");
			tws_feat("XMAS: Christmas track list built (mus_Xmas_*)", ds_exists(global.dl_Xmas_MUSIC, ds_type_list) && ds_list_size(global.dl_Xmas_MUSIC) > 0, "tracks=" + string(ds_list_size(global.dl_Xmas_MUSIC)));
			var _xmu = 0, _xbad = ""; for (var _xq = 0; audio_exists(_xq); _xq++) { var _xqn = audio_get_name(_xq); if (string_pos("mus_Xmas", _xqn) == 1) { if (sound_is_audio_group(_xq, audiogroup_mus)) _xmu++; else _xbad = _xqn; } } /* 12-18: unregistered = played as SFX, restarted every frame (clicking) */
			tws_feat("XMAS: every mus_Xmas* track is registered as MUSIC", _xmu > 0 && _xbad == "", "music=" + string(_xmu) + " first_bad=" + _xbad);
			/* 12-18 (owner: "!music overlaps, 2 songs"): an UNREGISTERED jukebox track must still stop the room music */
			if (variable_global_exists("jukebox_count") && global.jukebox_count > 0)
			{
				jukebox_build_playlist();
				var _ju = -1; for (var _jq = 0; _jq < global.jukebox_count; _jq++) { var _ja = global.jukebox_assets[_jq]; if (_ja != -1 && !sound_is_audio_group(_ja, audiogroup_mus)) { _ju = _jq; break; } }
				if (_ju >= 0)
				{
					var _jroom = Audio.mus_rm_inst, _jidx0 = global.jukebox_idx, _jon0 = global.jukebox_on;
					var _jwas = (_jroom && audio_is_playing(_jroom));
					global.jukebox_idx = _ju; global.jukebox_on = true; jukebox_play();
					var _jnew = global.jukebox_inst;
					tws_feat("JUKEBOX: an unregistered track stops the room music (no 2 songs)", _jnew && audio_is_playing(_jnew) && !(_jwas && audio_is_playing(_jroom)) && Audio.mus_rm_inst == _jnew, "track=" + audio_get_name(global.jukebox_assets[_ju]) + " room_was_playing=" + string(_jwas));
					if (_jnew && audio_is_playing(_jnew)) audio_stop_sound(_jnew);
					global.jukebox_inst = 0; global.jukebox_idx = _jidx0; global.jukebox_on = _jon0;
				}
				else tws_feat("JUKEBOX: an unregistered track stops the room music (no 2 songs)", true, "no unregistered tracks in this build");
			}
			global.tw_points_on = _xp0;
		}
		if (global.tws_t == 296) tws_shot("xmas_present");
		if (global.tws_t == 297 && variable_global_exists("tws_santa") && instance_exists(global.tws_santa))
		{
			var _sg = global.tws_santa, _sgs = "";
			with (_sg) { _sgs = "drawX=" + string(drawX) + " drawY=" + string(drawY) + " yt=" + string(yt) + " spr=" + (sprite_exists(sprite) ? sprite_get_name(sprite) : "none") + " w,h=" + string(sprite_get_width(sprite)) + "," + string(sprite_get_height(sprite)) + " off=" + string(sprite_get_xoffset(sprite)) + "," + string(sprite_get_yoffset(sprite)) + " sc=" + string(xScale) + "," + string(yScale) + " scr_draw_is_present=" + string(scr_draw == tw_present_draw); }
			tws_log("   santa geometry: " + _sgs);
			tws_feat("!present coal: the present draw survived the init frame (per-frame re-apply)", _sg.scr_draw == tw_present_draw, _sgs);
			tws_feat("!present coal: the wrapped Moblin is held (no walk, no spear: behavior 0, timer > 0, hspd 0)", _sg.behavior == 0 && _sg.timer > 0 && _sg.hspd == 0, "behavior=" + string(_sg.behavior) + " timer=" + string(_sg.timer) + " hspd=" + string(_sg.hspd));
			_sg.tw_present = 0; // open the box now: the next frames show the Santa Moblin itself
			with (all) { if (variable_instance_exists(id, "tw_present") && id != _sg) instance_destroy(); } // only the Moblin stays for the frame
		}
		if (global.tws_t == 298 + 60) tws_shot("santa_moblin");
		if (global.tws_t == 328)
		{   // 12-16 Santa's sleigh
			global.tw_sleigh_cd = 0; global.tw_sleigh_p = -1; global.tw_sleigh_timer = 99999;
			global.tws_po_sleigh = global.tw_points_on; global.tw_points_on = false;
			tws_feat("SLEIGH: sprites exist (spr_xmas_sleigh1/2)", asset_get_index("spr_xmas_sleigh1") >= 0 && asset_get_index("spr_xmas_sleigh2") >= 0, "");
			var _sl1 = tws_line("tstchatter", "!sleigh");
			tws_feat("!sleigh starts a pass (HO HO HO toast, sleigh on screen)", string_pos("HO HO HO", _sl1) > 0 && global.tw_sleigh_p >= 0, _sl1);
			var _sl2 = tws_line("tstchatter", "!santa");
			tws_feat("!santa while it is overhead is refused", string_pos("already", _sl2) > 0, _sl2);
			var _xf = global.tw_xmas_force; global.tw_xmas_force = 0;
			var _sl3 = tws_line("tstchatter", "!hohoho");
			tws_feat("!hohoho out of season is refused", string_pos("Dec 1 to Jan 6", _sl3) > 0, _sl3);
			global.tw_xmas_force = _xf;
			global.tw_sleigh_p = 0.5; global.tw_sleigh_gift = true; global.tw_sleigh_dropped = false; // the drop lands next frame
		}
		if (global.tws_t == 335)
		{   // Codex 12-16 fixes
			var _sg1 = tws_line("tstchatter", "!song");
			tws_feat("!song (documented alias of !np) answers", string_pos("needs", _sg1) == 0 && string_pos("did you mean", _sg1) == 0 && _sg1 != "", _sg1);
			var _vs0 = global.tw_vs_mode; global.tw_vs_mode = true;
			var _sg2 = tws_line("tstchatter", "!spell life");
			tws_feat("VS CHAT blocks !spell life (Codex: the gate ran before the spell translation)", string_pos("BLOCKED", _sg2) > 0, _sg2);
			global.tw_vs_mode = _vs0;
		}
		if (global.tws_t == 330)
		{
			var _np = 0; with (all) { if (variable_instance_exists(id, "tw_present") && tw_present > 0) _np++; }
			tws_feat("SLEIGH: a gift pass drops one present over Link", _np >= 1 && global.tw_sleigh_dropped, "boxes=" + string(_np));
			tws_shot("sleigh");
		}
		if (global.tws_t == 331)
		{   // 12-24: a !sleigh that could not drop owes the present; a pass of Santa's own does not
			with (all) { if (variable_instance_exists(id, "tw_present")) instance_destroy(); }
			global.tw_sleigh_owed = 0;
			tw_sleigh_start(true, false); global.tw_sleigh_p = 1; tw_sleigh_tick(); var _ow0 = global.tw_sleigh_owed;
			tw_sleigh_start(true, true);  global.tw_sleigh_p = 1; tw_sleigh_tick(); var _ow1 = global.tw_sleigh_owed;
			tws_feat("SLEIGH: a !sleigh with no place to drop owes its present, Santa's own pass does not", _ow0 == 0 && _ow1 == 1 && global.tw_sleigh_p < 0, "own=" + string(_ow0) + " chat=" + string(_ow1));
			global.tw_sleigh_owed_t = 88;
		}
		if (global.tws_t == 334)
		{
			var _no = 0; with (all) { if (variable_instance_exists(id, "tw_present") && tw_present > 0) _no++; }
			tws_feat("SLEIGH: the owed present lands, once", _no == 1 && global.tw_sleigh_owed == 0, "boxes=" + string(_no) + " owed=" + string(global.tw_sleigh_owed));
		}
		if (global.tws_t == 340) { global.tw_sleigh_p = -1; global.tw_sleigh_cd = 0; global.tw_sleigh_timer = (150 + irandom(150)) * 60; global.tw_points_on = global.tws_po_sleigh; }
		if (global.tws_t == 298)
		{   // Codex review 12-16: !toasty = a forced Toasty on the FLAWLESS path (it returned before the enqueue since 11-20)
			var _se0 = global.tw_splash_enabled; global.tw_splash_enabled = true;
			global.tw_splash_queue = []; twitch_apply("toasty", "", "tstfeat", 0);
			var _hasc = false, _hasf = false;
			for (var _qi = 0; _qi < array_length(global.tw_splash_queue); _qi++) { var _qe = global.tw_splash_queue[_qi]; if (is_struct(_qe) && variable_struct_exists(_qe, "corner") && _qe.corner) _hasc = true; else _hasf = true; }
			tws_feat("!toasty: Toasty pops on its own (corner entry queued, no FLAWLESS line)", _hasc && !_hasf, "queue=" + string(array_length(global.tw_splash_queue)));
			global.tw_splash_queue = []; global.tw_splash_spr = -1; global.tw_splash_wait = 0; global.tw_toasty_force = false; global.tw_splash_enabled = _se0;
			var _kp2 = ["snd_mk2_flawless"]; for (var _ki2 = 0; _ki2 < array_length(_kp2); _ki2++) { var _ka2 = asset_get_index(_kp2[_ki2]); if (_ka2 >= 0) audio_stop_sound(_ka2); }
		}
		if (global.tws_t == 300)
		{   // 12-18 NAVI VOICE: the clip exists and plays; row off = silent
			var _nv0 = global.tw_navi_voice, _ns = asset_get_index("snd_navi_heylisten");
			global.tw_navi_voice = false; if (_ns != -1) audio_stop_sound(_ns);
			var _noff = tw_navi_say();
			global.tw_navi_voice = true;  var _non = tw_navi_say();
			var _nl = ["snd_navi_watchout", "snd_navi_look", "snd_navi_hello"], _nn = 0;
			for (var _ni = 0; _ni < 3; _ni++) if (tw_navi_say(_nl[_ni])) _nn++;
			var _nbad = 0; repeat (200) { if (tw_navi_pick(false) == "snd_navi_watchout") _nbad++; var _np1 = tw_navi_pick(true); if (_np1 == "snd_navi_look" || _np1 == "snd_navi_hello") _nbad++; }
			tws_feat("NAVI VOICE: watch out / look / hello all play, watch out only on a nasty verb", _nn == 3 && _nbad == 0, "played=" + string(_nn) + " wrong picks=" + string(_nbad));
			global.tw_navi_voice = _nv0;
			tws_feat("NAVI VOICE: hey listen plays when on, silent when off", _ns != -1 && !_noff && _non, "asset=" + string(_ns) + " off=" + string(_noff) + " on=" + string(_non) + " len=" + string(_ns != -1 ? audio_sound_length(_ns) : 0));
		}
		if (global.tws_t == 299 + 60)
		{
			with (all) { if (variable_instance_exists(id, "tw_present")) instance_destroy(); }
			global.tw_xmas_force = -1; global.tw_xmas_on = true; // back to the calendar for the rest of the run
		}
		// 10-14 fun round: !bet / !bounty / !babality through the real chat entry (no boss on a town screen)
		if (global.tws_t == 300)
		{
			tw_points_add("tstgamb", 100); // its own chatter: the vote check at 720 reads the other balances
			var _b0 = tw_points_get("tstgamb");
			var _t = tws_line("tstgamb", "!bet win 20");
			tws_feat("!bet with no boss on screen is refused and costs nothing", string_pos("no boss", string(global.tw_toast)) > 0 && tw_points_get("tstgamb") == _b0 + 1,
			         "toast='" + string(global.tw_toast) + "'  balance " + string(_b0) + " -> " + string(tw_points_get("tstgamb")) + "   " + _t);
		}
		if (global.tws_t == 330)
		{
			var _t = tws_line("tstgamb", "!bounty moblin 20");
			tws_feat("!bounty is off by default", string_pos("bounties are off", string(global.tw_toast)) > 0, "toast='" + string(global.tw_toast) + "'   " + _t);
		}
		if (global.tws_t == 360)
		{
			global.tw_bounty_on = true;
			var _b0 = tw_points_get("tstgamb");
			var _t = tws_line("tstgamb", "!bounty moblin 20");
			var _nb = (ds_exists(global.tw_bounties, ds_type_map)) ? ds_map_size(global.tw_bounties) : -1;
			tws_feat("!bounty moblin 20 (bounty=1) opens one bounty and takes the 20", _nb == 1 && tw_points_get("tstgamb") == _b0 + 1 - 20,
			         "open=" + string(_nb) + "  balance " + string(_b0) + " -> " + string(tw_points_get("tstgamb")) + "   " + _t);
			if (ds_exists(global.tw_bounties, ds_type_map)) ds_map_clear(global.tw_bounties);
			global.tw_bounty_on = false;
		}
		if (global.tws_t == 390)
		{
			// 10-24: the Babality is a splash-queue step now (it used to fire over the FLAWLESS line).
			// At send time only the queue entry exists; the shrink lands once the FLAWLESS text
			// (100 frames) and the 20-frame gap have run -> checked at 520.
			var _t = tws_line("tstgamb", "!babality");
			var _queued = false;
			if (is_array(global.tw_splash_queue))
			{   for (var _qi = 0; _qi < array_length(global.tw_splash_queue); _qi++)
			    {   var _qe = global.tw_splash_queue[_qi]; if (is_struct(_qe) && variable_struct_exists(_qe, "fn") && is_method(_qe.fn)) _queued = true;  }
			}
			var _hit0 = false;
			for (var _bi = 0; _bi < array_length(global.tw_active); _bi++)
			{   var _be = global.tw_active[_bi]; if (is_struct(_be) && variable_struct_exists(_be, "verb") && _be.verb == "babality") _hit0 = true;  }
			tws_feat("!babality queues the Babality behind FLAWLESS instead of firing over it", _queued && !_hit0, "queued=" + string(_queued) + "  shrunk already=" + string(_hit0) + "   " + _t);
		}
		if (global.tws_t == 520)
		{
			var _hit = false;
			for (var _bi = 0; _bi < array_length(global.tw_active); _bi++)
			{   var _be = global.tw_active[_bi]; if (is_struct(_be) && variable_struct_exists(_be, "verb") && _be.verb == "babality") _hit = true;  }
			var _sc = instance_exists(global.pc) && variable_instance_exists(global.pc, "tw_scale_mul") ? global.pc.tw_scale_mul : -1;
			tws_feat("!babality shrinks Link to 0.45 on a timer once its queue step runs", _hit && _sc == 0.45, "entry=" + string(_hit) + "  scale=" + string(_sc));
		}
		// 10-24: the whole !spawn table, every version, in batches of 10 rows (then !smite clears the
		// room). A version with no data table entry would throw in the object's init -> the run dies
		// here instead of on Lane's stream.
		if (global.tws_t == 545 || global.tws_t == 585 || global.tws_t == 625 || global.tws_t == 665)
		{
			// the bet checks above turned the points economy on; these are harness spawns, not chat
			global.tw_points_on = false;
			var _tb = tw_spawn_table();
			var _b  = (global.tws_t - 545) div 40;
			var _lo = _b * 10, _hi = min(array_length(_tb), _lo + 10);
			var _made = 0, _want = 0;
			for (var _ti = _lo; _ti < _hi; _ti++)
			{
				var _r  = _tb[_ti];
				var _s1 = GameObject_create(global.pc.xl + 32, global.pc.yt, _r[0], 1);     _want++; if (_s1 != noone && instance_exists(_s1)) _made++;
				if (_r[1] > 1)
				{   var _s2 = GameObject_create(global.pc.xl + 48, global.pc.yt, _r[0], _r[1]); _want++; if (_s2 != noone && instance_exists(_s2)) _made++;  }
			}
			tws_feat("spawn table batch " + string(_b) + " (rows " + string(_lo) + "-" + string(_hi - 1) + "): first and last version create", _made == _want, string(_made) + "/" + string(_want));
			tws_line("tstchatter", "!smite");
		}
		if (global.tws_t == 685)
		{
			// Halloween week 2026: forced on, the two verbs and the spooky shuffle answer; forced off, the gamble refuses
			global.tw_points_on = false;
			var _hf = global.tw_halloween_force;
			global.tw_halloween_force = 1;
			var _lh0 = global.tw_last_hurter, _lht0 = global.tw_last_hurter_t, _lhv0 = global.tw_last_hurt_verb;
			var _tt = tws_line("tstchatter", "!trickortreat");
			tws_feat("!trickortreat in Halloween week pays out a TREAT or a TRICK", tw_halloween() && (string_pos("TREAT", _tt) > 0 || string_pos("TRICK", _tt) > 0), _tt);
			var _tt2 = tws_line("tstchatter", "!trickortreat");
			tws_feat("a second knock inside 5 minutes is refused", string_pos("one knock", _tt2) > 0, _tt2);
			var _th = tws_line("tstchatter", "!haunt");
			tws_feat("!haunt arms dark + ghost and is free in Halloween week", global.tw_dark && global.tw_ghost && tw_points_cost("haunt") == 0 && string_pos("HAUNTED", _th) > 0, _th);
			var _tm = tws_line("tstchatter", "!music spooky");
			var _tmn = (variable_global_exists("jukebox_names") && is_array(global.jukebox_names) && global.jukebox_idx >= 0 && global.jukebox_idx < array_length(global.jukebox_names))
			         ? string(global.jukebox_names[global.jukebox_idx]) : "";
			tws_feat("!music spooky picks a Castlevania track", global.jukebox_on && string_pos("castlevania", string_lower(_tmn)) > 0, "now playing=" + _tmn + "   " + _tm);
			tws_line("tstchatter", "!smite");
			global.tw_halloween_force = 0;
			var _tt3 = tws_line("tstchatter", "!trickortreat");
			tws_feat("!trickortreat outside Halloween week is refused", !tw_halloween() && (string_pos("Halloween week", _tt3) > 0 || string_pos("Oct 24", _tt3) > 0) && tw_points_cost("haunt") == 30, _tt3);
			global.tw_halloween_force = _hf;
			// end the 20 s haunt + the song so the next block starts clean
			for (var _ki = array_length(global.tw_active) - 1; _ki >= 0; _ki--)
			{   var _ke = global.tw_active[_ki]; if (is_struct(_ke) && variable_struct_exists(_ke, "restore")) { _ke.restore(); } array_delete(global.tw_active, _ki, 1);  }
			global.tw_last_hurter = _lh0; global.tw_last_hurter_t = _lht0; global.tw_last_hurt_verb = _lhv0;
		}
		if (global.tws_t == 700)
		{
			global.tw_points_on = false; // free commands for the harness chatter
			// the vote check at 720 reads who hurt Link last; these hostile verbs must not change that
			var _lh = global.tw_last_hurter, _lht = global.tw_last_hurter_t, _lhv = global.tw_last_hurt_verb;
			var _l0 = tw_pc_atk_level();
			var _t  = tws_line("tstchatter", "!rust");
			tws_feat("!rust lowers the sword lookup level by 2 (floor 1)", tw_pc_atk_level() == max(1, f.level_atk - 2) && global.tw_rust_lvls == 2,
			         "level " + string(_l0) + " -> " + string(tw_pc_atk_level()) + "   " + _t);
			var _t2 = tws_line("tstchatter", "!adhd 3");
			tws_feat("!adhd arms the forced walk", global.tw_adhd, _t2);
			var _t3 = tws_line("tstchatter", "!slimed 3 2");
			var _sl = false;
			for (var _bi = 0; _bi < array_length(global.tw_active); _bi++)
			{   var _be = global.tw_active[_bi]; if (is_struct(_be) && variable_struct_exists(_be, "verb") && _be.verb == "slimed") _sl = true;  }
			tws_feat("!slimed 3 2 arms a 2 s rank-3 rain", _sl && string_pos("rank 3", _t3) > 0 && string_pos("2s", _t3) > 0, _t3);
			var _t4 = tws_line("tstchatter", "!spawn blue goriya 2");
			tws_feat("!spawn blue goriya 2 picks the top Goriya version", string_pos("goriya v3", _t4) > 0, _t4);
			var _t5 = tws_line("tstchatter", "!spawn random");
			tws_feat("!spawn random spawns something", string_pos("spawn 1", _t5) > 0 && string_pos("unknown", _t5) == 0, _t5);
			tws_line("tstchatter", "!smite");
			// Lane 10-28: !beef -- the Goriya is spawned here and read at 712, after its init has set hp
			// (on the spawn frame hp is still the uninitialised sentinel, -9981 in the 16:28 run)
			tws_line("tstchatter", "!spawn goriya");
			global.tw_last_hurter = _lh; global.tw_last_hurter_t = _lht; global.tw_last_hurt_verb = _lhv;
		}
		if (global.tws_t == 702)
		{   // owner 12-16: "beef mobs suffer the same thing" (bilinear smear at 1.5x) -> a beefed Moblin next to Link, one frame for the eye
			var _bf = (global.pc.xScale < 0) ? -1 : 1;
			global.tws_beef_mob = GameObject_create(clamp(global.pc.xl + 56 * _bf, 16, g.rm_w - 32), global.pc.yt, MoblA, 1);
			if (instance_exists(global.tws_beef_mob)) { global.tws_beef_mob.behavior = 0; global.tws_beef_mob.timer = 60; global.tws_beef_mob.hspd = 0; }
			var _lh0 = variable_global_exists("tw_last_hurter") ? global.tw_last_hurter : ""; // beef is a hurter verb; the vote check at 720 reads the last one
			twitch_apply("beef", "", "tstfeat", 0);
			global.tw_last_hurter = _lh0;
			tws_feat("!beef on for the frame (1.5x enemy draw, nearest sampling)", variable_global_exists("tw_beef") && global.tw_beef && instance_exists(global.tws_beef_mob), "");
		}
		if (global.tws_t == 709) tws_shot("beef");
		if (global.tws_t == 710) { if (instance_exists(global.tws_beef_mob)) instance_destroy(global.tws_beef_mob); tw_effects_clear_all(false, false); }
		if (global.tws_t == 711)
		{   // 12-17: the music aliases resolve to real tracks
			var _po_m = global.tw_points_on; global.tw_points_on = false;
			var _ma = tws_line("tstchatter", "!music evilsanta");
			var _man = (global.jukebox_idx >= 0 && global.jukebox_idx < array_length(global.jukebox_names)) ? string(global.jukebox_names[global.jukebox_idx]) : "";
			tws_feat("!music evilsanta plays the Daze Anti-Claus theme", global.jukebox_on && string_pos("ANTICLAUS", string_upper(_man)) > 0, "now playing=" + _man + "   " + _ma);
			var _mb = tws_line("tstchatter", "!music metalxmas");
			var _mbn = (global.jukebox_idx >= 0 && global.jukebox_idx < array_length(global.jukebox_names)) ? string(global.jukebox_names[global.jukebox_idx]) : "";
			tws_feat("!music metalxmas picks an open-licence metal carol", global.jukebox_on && string_pos("XMASMETAL", string_upper(_mbn)) > 0, "now playing=" + _mbn + "   " + _mb);
			global.tw_points_on = _po_m;
		}
		if (global.tws_t == 712)
		{
			global.tw_points_on = false;
			var _lh = global.tw_last_hurter, _lht = global.tw_last_hurter_t, _lhv = global.tw_last_hurt_verb;
			// the LIVE Goriya, not the smited one still in its death frames (hp -9981 = 18 - 9999 from !smite)
			var _bg = noone;
			with (GoriA) { if (hp > 0) { _bg = id; break; } }
			var _bh0 = (_bg != noone && instance_exists(_bg)) ? _bg.hp : -1;
			var _t6 = tws_line("tstchatter", "!beef 3");
			var _bh1 = (_bg != noone && instance_exists(_bg)) ? _bg.hp : -1;
			tws_feat("!beef doubles a live mob's HP, sets double damage and the big-sprite flag",
			         _bh0 > 0 && _bh1 == _bh0 * 2 && global.tw_beef && global.tw_dmg_mult == 2, "hp " + string(_bh0) + " -> " + string(_bh1) + "   " + _t6);
			for (var _bi2 = array_length(global.tw_active) - 1; _bi2 >= 0; _bi2--)
			{   var _be2 = global.tw_active[_bi2]; if (is_struct(_be2) && variable_struct_exists(_be2, "verb") && _be2.verb == "beef") { _be2.restore(); array_delete(global.tw_active, _bi2, 1); }  }
			var _bh2 = (_bg != noone && instance_exists(_bg)) ? _bg.hp : -1;
			tws_feat("!beef restore halves the HP back and clears the flags", _bh2 == _bh0 && !global.tw_beef && global.tw_dmg_mult == 1, "hp " + string(_bh1) + " -> " + string(_bh2));
			tws_line("tstchatter", "!smite");
			global.tw_last_hurter = _lh; global.tw_last_hurter_t = _lht; global.tw_last_hurt_verb = _lhv;
		}
		if (global.tws_t == 420)
		{
			if (!ds_exists(global.tw_bets, ds_type_map)) global.tw_bets = ds_map_create();
			var _b0 = tw_points_get("tstgamb");
			global.tw_bets[? "tstgamb"] = "win,20";
			global.tw_bets[? "tstpoor"] = "death,10";
			tw_bets_resolve("flawless");
			tws_feat("a flawless pays the win bettor 2x and clears the book", tw_points_get("tstgamb") == _b0 + 40 && ds_map_size(global.tw_bets) == 0,
			         "balance " + string(_b0) + " -> " + string(tw_points_get("tstgamb")) + "  book=" + string(ds_map_size(global.tw_bets)));
		}
		// ---- 11-08: NO MERCY + FAST MUSIC rows (Lane's 11-06 stream). Direct twitch_apply, so cooldowns
		// and prices can't refuse them and fake a result.
		if (global.tws_t == 440)
		{
			var _cm0 = global.tw_challenge_on;
			global.tw_challenge_on = false; global.tw_apply_refused = false; global.tw_toast = "";
			twitch_apply("challenge", "", "tstfeat", 0);
			tws_feat("NO MERCY off refuses !challenge", !global.tw_challenge && string_pos("turned off", string(global.tw_toast)) > 0, string(global.tw_toast));
			global.tw_challenge_on = _cm0;
			global.tws_fm0 = global.tw_fast_music;
			global.tw_fast_music = true;
			twitch_apply("speed", "5", "tstfeat", 0);
		}
		if (global.tws_t == 460)
		{
			var _mi = Audio.mus_rm_inst, _mp = (_mi > 0 && audio_is_playing(_mi));
			if (!_mp) tws_log("   FAST MUSIC: no room music playing here, pitch checks skipped");
			else tws_feat("FAST MUSIC: music plays at 1.25x while !speed runs", abs(audio_sound_get_pitch(_mi) - 1.25) < 0.01, "pitch=" + string(audio_sound_get_pitch(_mi)) + " speed_mul=" + string(global.pc.tw_speed_mul));
			global.tw_fast_music = false;
		}
		if (global.tws_t == 470)
		{
			var _mi = Audio.mus_rm_inst;
			if (_mi > 0 && audio_is_playing(_mi)) tws_feat("FAST MUSIC off puts the pitch back mid-!speed", abs(audio_sound_get_pitch(_mi) - 1) < 0.01, "pitch=" + string(audio_sound_get_pitch(_mi)));
			global.tw_fast_music = true;
			tw_effects_clear_all(false, false);
		}
		if (global.tws_t == 490)
		{
			var _mi = Audio.mus_rm_inst;
			if (_mi > 0 && audio_is_playing(_mi)) tws_feat("FAST MUSIC: pitch is back to 1 when !speed ends", abs(audio_sound_get_pitch(_mi) - 1) < 0.01 && global.pc.tw_speed_mul == 1, "pitch=" + string(audio_sound_get_pitch(_mi)));
			global.tw_fast_music = global.tws_fm0;
		}
		// 12-19 TEXT TO SPEECH (scripts/tts, zalia_tts.dll): !say / !shutup through raw chat lines.
		// Volume 0 the whole time (silent), the owner's TTS settings put back at 640.
		if (global.tws_t == 600)
		{
			global.tws_tts0 = { on : global.tts_on, who : global.tts_who, vol : global.tts_volume, voice : global.tts_voice, names : global.tts_names,
			                    byp : (!variable_global_exists("tw_mod_bypass") || global.tw_mod_bypass) };
			global.tts_volume = 0; tts_apply();
			global.tts_names  = false;
			global.tw_mod_bypass = true;
			tws_feat("TTS: zalia_tts.dll loaded and tts_ready() reached 1", tts_available() && global.tts_state == 1,
			         "dll_ok=" + string(global.tts_dll_ok) + " state=" + string(global.tts_state) + " voices=" + string(tts_voice_count()) + " voice0=" + tts_voice_label(0));
			if (ds_exists(global.tts_user_last, ds_type_map)) ds_map_clear(global.tts_user_last);
			global.tts_last_ms = -1000000; global.tts_last_text = "";
			// TTS off: nothing at all, not even for a mod
			global.tts_on = false;
			var _s1 = tws_line("tstmod", "!say this should stay silent", true);
			var _a1 = tts_say("internal call, row off");
			tws_feat("TTS off: !say (even a mod's) and tts_say() do nothing", _s1 == "" && !_a1 && global.tts_last_text == "" && !tts_is_speaking(), "toast='" + _s1 + "' api=" + string(_a1) + " speaking=" + string(tts_is_speaking()));
			// TTS on, WHO = MODS: a viewer is refused, a mod is read out
			global.tts_on = true; global.tts_who = 0;
			var _s2 = tws_line("tstsay", "!say hello from a viewer");
			tws_feat("TTS WHO=MODS: a viewer's !say is refused", string_pos("mods", _s2) > 0 && global.tts_last_text == "" && !tts_is_speaking(), "toast='" + _s2 + "' speaking=" + string(tts_is_speaking()));
			var _s3 = tws_line("tstmod", "!say hello from a mod", true);
			tws_feat("TTS WHO=MODS: a mod's !say is spoken (tts_is_speaking 1)", global.tts_last_text == "hello from a mod" && tts_is_speaking(), "text='" + global.tts_last_text + "' speaking=" + string(tts_is_speaking()) + " toast='" + _s3 + "'");
		}
		if (global.tws_t == 610)
		{
			tws_feat("TTS: the voice is really running 10 frames later (SAPI status, not just the queue)", tts_is_speaking(), "speaking=" + string(tts_is_speaking()));
			// 200-character cap, URLs -> "link", control characters out
			var _long = ""; repeat (30) _long += "abcdefghij";
			tws_line("tstmod", "!say " + _long, true);
			tws_feat("TTS: text is capped at 200 characters", string_length(global.tts_last_text) == 200, "in=" + string(string_length(_long)) + " out=" + string(string_length(global.tts_last_text)));
			tws_line("tstmod", "!say look https://evil.example/x?a=1 and www.foo.com or bit.ly/abc ok" + chr(7) + "done", true);
			tws_feat("TTS: URLs are read as link, control characters dropped", global.tts_last_text == "look link and link or link ok done", "text='" + global.tts_last_text + "'");
			// names prefix (tts_names=1)
			global.tts_names = true; tws_line("tstmod", "!say named", true); global.tts_names = false;
			tws_feat("TTS: tts_names=1 reads name says: text", global.tts_last_text == "tstmod says: named", "text='" + global.tts_last_text + "'");
			// SUBS+VIPS: a subscriber badge is enough, a plain viewer is not
			global.tts_who = 1; global.tts_last_text = "";
			global.tts_last_ms = -1000000; /* 12-23: the mod lines above started the 8 s gap, which refused the sub */
			global.tw_toast = ""; twitch_irc_handle_line("@badges=subscriber/12;mod=0 :tstsub!tstsub@tmi.twitch.tv PRIVMSG #z :!say a sub line");
			var _sub = global.tts_last_text;
			global.tts_last_ms = -1000000; global.tts_toast_ms = -1000000;
			global.tw_toast = ""; twitch_irc_handle_line("@badges=vip/1;mod=0 :tstvip!tstvip@tmi.twitch.tv PRIVMSG #z :!say a vip line");
			var _vip = global.tts_last_text; global.tts_last_ms = -1000000; global.tts_last_text = "";
			var _s4 = tws_line("tstsay", "!say plain viewer");
			tws_feat("TTS WHO=SUBS+VIPS: sub and VIP badges pass, a plain viewer does not", _sub == "a sub line" && _vip == "a vip line" && global.tts_last_text == "" && string_pos("subs", _s4) > 0,
			         "sub='" + _sub + "' vip='" + _vip + "' viewer toast='" + _s4 + "'");
			// the 8 s gap between any two: a different viewer right after one is refused
			global.tts_who = 2; global.tts_toast_ms = -1000000;
			tws_line("tstgap1", "!say gap one", false);
			var _s4b = tws_line("tstgap2", "!say gap two");
			tws_feat("TTS: 8 s gap refuses the next viewer's !say", global.tts_last_text == "gap one" && string_pos("say cooldown", _s4b) > 0, "text='" + global.tts_last_text + "' toast='" + _s4b + "'");
			// cooldowns: EVERYONE, one viewer twice -> second refused; mods skip it
			global.tts_who = 2; global.tts_last_ms = -1000000; global.tts_last_text = ""; global.tts_toast_ms = -1000000;
			tws_line("tstsay", "!say first");
			var _c1 = global.tts_last_text; global.tts_last_ms = -1000000; global.tts_toast_ms = -1000000; // past the 8 s gap: only the 30 s per-chatter one is left
			var _s5 = tws_line("tstsay", "!say second");
			tws_feat("TTS: per-chatter 30 s cooldown refuses a second !say (and it costs nothing)", _c1 == "first" && global.tts_last_text == "first" && string_pos("say cooldown", _s5) > 0, "first='" + _c1 + "' toast='" + _s5 + "'");
			// !shutup: a viewer is refused, a mod stops it
			var _s6 = tws_line("tstsay", "!shutup");
			tws_feat("!shutup is mods only", string_pos("mods only", _s6) > 0 && tts_is_speaking(), "toast='" + _s6 + "' speaking=" + string(tts_is_speaking()));
			var _s7 = tws_line("tstmod", "!ttsstop", true);
			tws_feat("!ttsstop (alias) answers a mod", string_pos("tts stopped", _s7) > 0, "toast='" + _s7 + "'");
			tws_line("tstmod", "!say one more to stop", true);
			tws_line("tstmod", "!shutup", true);
		}
		if (global.tws_t == 640)
		{
			tws_feat("!shutup stops the voice (tts_is_speaking 0)", !tts_is_speaking(), "speaking=" + string(tts_is_speaking()));
			var _k = global.tws_tts0;
			global.tts_on = _k.on; global.tts_who = _k.who; global.tts_volume = _k.vol; global.tts_voice = _k.voice; global.tts_names = _k.names;
			global.tw_mod_bypass = _k.byp;
			tts_apply();
			if (ds_exists(global.tts_user_last, ds_type_map)) ds_map_clear(global.tts_user_last);
			global.tts_last_ms = -1000000; global.tts_last_text = "";
		}
		if (global.tws_t >= 720)
		{
			var _lh = variable_global_exists("tw_last_hurter") ? string(global.tw_last_hurter) : "";
			tws_feat("the vote ended and FLIP fired in the starter's name, at no charge", !tw_vote_active() && _lh == "tstrich" && tw_points_get("tstrich") == global.tws_feat0.bal_after_swarm,
			         "vote running=" + string(tw_vote_active()) + "  last hurter='" + _lh + "'  balance " + string(tw_points_get("tstrich")));
			// leave nothing behind: test chatters out of the points maps, effects off, flags restored
			var _names = ["tstchatter", "tstcd", "tstmod", "tstvic", "tstpoor", "tstrich", "tstgamb", "tstsay", "tstsub", "tstvip", "tstgap1", "tstgap2"];
			for (var _ni = 0; _ni < array_length(_names); _ni++)
			{
				if (variable_global_exists("tw_points")      && ds_exists(global.tw_points,      ds_type_map)) ds_map_delete(global.tw_points,      _names[_ni]);
				if (variable_global_exists("tw_points_seen") && ds_exists(global.tw_points_seen, ds_type_map)) ds_map_delete(global.tw_points_seen, _names[_ni]);
				if (variable_global_exists("tw_points_rate") && ds_exists(global.tw_points_rate, ds_type_map)) ds_map_delete(global.tw_points_rate, _names[_ni]);
			}
			global.tw_points_dirty = global.tws_feat0.dirty;
			global.tw_points_on    = false;
			global.tw_last_hurter  = "";
			tw_effects_clear_all(false, false);
			if (global.tw_selftest_mode == "feat") { tws_finish("feat only"); exit; }
			tws_go("zone_start");
		}
		break;

	case "edge":
		// Flag text "edge" (~75 s): the rows the 2026-10-01 review left as "fixed, not exercised"
		// or "not tested". Stages, in order:
		//   0  a wiped queued !swarm is refunded; !spawn mid room-change; !ice 20 on the strip
		//   2  file_load on corrupt slot files; the writer and file_save against a locked file
		//  50  !challenge through a death in a palace, and off when the palace is left
		//   3  the DEATH COUNTER and CHATTER COOLDOWN rows worked with real key presses
		//   4  Alt+Enter and Escape in fullscreen, also real key presses
		//   6  last life: KILLED BY plate, then GG / EZ on the game-over screen (ends the run)
		// Keys go in through keyboard_key_press, so the game reads them exactly as it reads the
		// keyboard -- but only while the window has focus (selftest_edge.ps1 raises it). The file
		// checks never touch a real slot: the slot's file NAME is aimed at a scratch file for the
		// one call. selftest_edge.ps1 also holds "_tws_locked.txt" open for the locked-file
		// checks, backs up and restores every settings and save file, and boots a second time
		// with flag text "edge2" to see what survived the restart.
		if (variable_global_exists("tw_points_frame")) global.tw_points_saved = global.tw_points_frame; // no points.txt write while test chatters are in the map
		global.tws_et++;
		var _eom = global.OPTIONS_MENU;
		switch (global.tws_es)
		{
		case 0:
			if (!tws_live()) { global.tws_et = 0; break; }
			if (global.tws_et < 30) break;
			tws_log("---- edge checks in " + g.rm_name);
			global.tws_zone_label = "edge";
			global.tws_edge0 = {
				dirty : (variable_global_exists("tw_points_dirty") && global.tw_points_dirty),
				hud   : (!variable_global_exists("tw_effects_hud") || global.tw_effects_hud),
				game  : tw_toast_secs_get("game")
			};
			global.tw_user_cooldown_frames = 0;
			var _et;

			// a paid, queued !swarm that a death wipes before it lands is handed back
			global.tw_points_on = true;
			tw_points_add("tstrich", 100);
			var _ecut = g.cutscene;
			g.cutscene = true;
			_et = tws_line("tstrich", "!swarm 3");
			g.cutscene = _ecut;
			var _ebalq = tw_points_get("tstrich");
			var _eqn   = array_length(global.tw_swarm_queue);
			tw_effects_clear_all(true, false);
			tws_feat("a queued !swarm wiped by a death is refunded", _eqn == 1 && _ebalq < 100 && tw_points_get("tstrich") == _ebalq + 25 && array_length(global.tw_swarm_queue) == 0,
			         "queued=" + string(_eqn) + "  balance after paying " + string(_ebalq) + " -> after the wipe " + string(tw_points_get("tstrich")) + "   " + _et);

			// a spawn that arrives while the room is being changed
			var _een  = instance_number(Enemy);
			var _ecrt = g.ChangeRoom_timer;
			var _ebal = tw_points_get("tstrich");
			g.ChangeRoom_timer = 5;
			_et = tws_line("tstrich", "!spawn goriya");
			g.ChangeRoom_timer = _ecrt;
			tws_feat("!spawn during a room change fizzles, spawns nothing, costs nothing", string_pos("fizzled", _et) > 0 && instance_number(Enemy) == _een && tw_points_get("tstrich") >= _ebal,
			         "enemies " + string(_een) + " -> " + string(instance_number(Enemy)) + "  balance " + string(_ebal) + " -> " + string(tw_points_get("tstrich")) + "   " + _et);
			global.tw_points_on = false;

			// "!ice 20 shows ICE 20S top-right": the entry the strip reads, then a screenshot of it
			global.tw_effects_hud = true;
			_et = tws_line("tstchatter", "!ice 20");
			var _eie = undefined;
			for (var _ei = 0; _ei < array_length(global.tw_active); _ei++)
			{   var _eix = global.tw_active[_ei]; if (is_struct(_eix) && variable_struct_exists(_eix, "verb") && string_pos("ice", string(_eix.verb)) == 1) _eie = _eix;  }
			tws_feat("!ice 20 runs 20 s and carries the tag the EFFECT TIMERS strip prints", is_struct(_eie) && _eie.frames >= 1190 && _eie.frames <= 1200,
			         (is_struct(_eie) ? "strip row '" + string_upper(string(_eie.verb)) + " " + string(ceil(_eie.frames / 60)) + "S'" : "no tagged entry") + "   " + _et);
			tws_stage(1);
			break;

		case 1:
			if (global.tws_et < 40) break;
			tws_shot("ice20_strip");
			tw_effects_clear_all(false, false);
			global.tw_effects_hud = global.tws_edge0.hud;
			tws_stage(2);
			break;

		case 2:
			var _esl  = f.file_num;                      // the slot in play; its file NAME is re-aimed, the file is never opened
			var _enm0 = f.dl_file_names[| _esl - 1];
			var _epx0 = f.dl_FILE_NAME_PREFIX[| _esl - 1];
			var _escr = "_tws_scratch_save.txt";
			var _ebad = ["", " ", "garbage", "{\"a\":", "[1,2]", "{}"];
			var _esig0 = string(f.quest_num) + "/" + string(f.death_count) + "/" + string(g.rm_name);
			var _ecnt = 0, _ecd = "";
			for (var _ebi = 0; _ebi < array_length(_ebad); _ebi++)
			{
				var _ebh = file_text_open_write(working_directory + _escr);
				file_text_write_string(_ebh, _ebad[_ebi]);
				file_text_close(_ebh);
				global.tw_toasts = []; // the same plate twice within half a second is dropped as spam
				f.dl_file_names[| _esl - 1] = _escr;
				file_load(_esl);
				f.dl_file_names[| _esl - 1] = _enm0;
				var _ehit = (tws_plate("UNREADABLE") != "");
				if (_ehit) _ecnt++;
				_ecd += "  [" + _ebad[_ebi] + "]=" + (_ehit ? "refused" : "LOADED");
			}
			file_delete(working_directory + _escr);
			var _esig1 = string(f.quest_num) + "/" + string(f.death_count) + "/" + string(g.rm_name);
			tws_feat("file_load on six kinds of corrupt slot file: refused each time, the game in play untouched", _ecnt == array_length(_ebad) && _esig0 == _esig1,
			         tws_plate("UNREADABLE") + _ecd + "   state " + _esig0 + " -> " + _esig1);

			// an ordinary save, onto a scratch file nothing is holding: the writer reads its own
			// .tmp back before it swaps (file_text_holds), and a wrong "no" there would report
			// every save as failed. Real save text, real size.
			var _eok  = "_tws_scratch_save.txt";
			var _eoh  = file_text_open_write(working_directory + _eok);
			file_text_write_string(_eoh, "{\"save_name\":\"TWS\"}");
			file_text_close(_eoh);
			var _eokey = STR_Save + STR_File + hex_str(_esl) + STR_Encoded;
			var _eoenc = global.dm_save_file_data[? _eokey];
			var _eodm  = ds_map_create();
			ds_map_copy(_eodm, global.dm_save_file);
			global.tw_toasts = [];
			f.dl_file_names[| _esl - 1]       = _eok;
			f.dl_FILE_NAME_PREFIX[| _esl - 1] = "_tws_scratch";
			file_save(_esl, false);
			f.dl_file_names[| _esl - 1]       = _enm0;
			f.dl_FILE_NAME_PREFIX[| _esl - 1] = _epx0;
			var _eonew = global.dm_save_file_data[? _eokey];
			if (is_undefined(_eoenc)) ds_map_delete(global.dm_save_file_data, _eokey); else global.dm_save_file_data[? _eokey] = _eoenc;
			ds_map_copy(global.dm_save_file, _eodm);
			ds_map_destroy(_eodm);
			var _eolen = string_length(tws_file_text(_eok));
			tws_feat("an ordinary save writes the whole save, leaves no .tmp and raises no alarm", is_string(_eonew) && _eolen == string_length(_eonew) && _eolen > 500 && !file_exists(_eok + ".tmp") && tws_plate("NOT WRITTEN") == "",
			         "file " + string(_eolen) + " chars, save text " + (is_string(_eonew) ? string(string_length(_eonew)) : "-") + " chars, .tmp left=" + string(file_exists(_eok + ".tmp")) + ", plate '" + tws_plate("NOT WRITTEN") + "'");
			file_delete(working_directory + _eok);

			var _elk = "_tws_locked.txt";
			if (!file_exists(_elk)) tws_log("SKIP  [edge]  locked-file checks: selftest_edge.ps1 holds " + _elk + " open, and it is not there");
			else
			{
				// Another process holds the file open (others may read it, nobody may write or
				// delete it). First run of this, 2026-10-01: file_delete and file_rename both
				// returned false, file_text_open_write still handed back handle 1, the text did
				// not change, and the writer deleted its .tmp and reported success.
				var _ewr  = file_text_write_atomic(working_directory + _elk, "NEW TEXT");
				var _etmp = file_exists(_elk + ".tmp");
				tws_feat("a locked file: the writer says it failed and keeps the new text beside it", !_ewr && _etmp && tws_file_text(_elk + ".tmp") == "NEW TEXT",
				         "returned " + string(_ewr) + "  .tmp kept=" + string(_etmp) + "  .tmp holds '" + tws_file_text(_elk + ".tmp") + "'");
				if (_etmp) file_delete(working_directory + _elk + ".tmp");

				// file_save also refreshes its in-memory copies of the slot: put those back after
				var _ekey  = STR_Save + STR_File + hex_str(_esl) + STR_Encoded;
				var _eenc0 = global.dm_save_file_data[? _ekey];
				var _edm0  = ds_map_create();
				ds_map_copy(_edm0, global.dm_save_file);
				global.tw_toasts = [];
				f.dl_file_names[| _esl - 1]       = _elk;
				f.dl_FILE_NAME_PREFIX[| _esl - 1] = "_tws_scratch"; // keeps the slot's rando data / spoiler files out of it
				file_save(_esl, false);
				f.dl_file_names[| _esl - 1]       = _enm0;
				f.dl_FILE_NAME_PREFIX[| _esl - 1] = _epx0;
				if (is_undefined(_eenc0)) ds_map_delete(global.dm_save_file_data, _ekey); else global.dm_save_file_data[? _ekey] = _eenc0;
				ds_map_copy(global.dm_save_file, _edm0);
				ds_map_destroy(_edm0);
				tws_feat("file_save on a locked slot file puts up SAVE " + string(_esl) + " NOT WRITTEN", tws_plate("NOT WRITTEN") != "", tws_plate("NOT WRITTEN"));
				if (file_exists(_elk + ".tmp")) file_delete(working_directory + _elk + ".tmp");
			}
			global.tw_toasts = [];
			tws_stage(50);
			break;

		case 50:
			if (!tws_live()) { global.tws_et = 0; break; }
			tw_effects_clear_all(false, false);
			if (!tws_warp("_PalcA_01")) { tws_log("FAIL  [edge]  !challenge test: no exit found for _PalcA_01"); tws_stage(3); break; }
			tws_stage(51);
			break;

		case 51:
			if (!tws_live()) { global.tws_et = 0; break; }
			if (global.tws_et < 120) break;
			if (g.dungeon_num <= 0) { tws_log("FAIL  [edge]  !challenge test: the warp did not land in a palace (" + g.rm_name + ")"); tws_stage(3); break; }
			tws_log("---- !challenge through a death, in " + g.rm_name + " (palace " + string(g.dungeon_num) + ")");
			global.tw_toast = ""; global.tw_toast_timer = 0;
			tws_say("challenge");
			global.tws_chal_lost = "";
			tws_feat("!challenge switches on in a palace", global.tw_challenge && global.tw_flip, string(global.tw_toast));
			tws_stage(52);
			break;

		case 52:
			if (global.tws_et < 60) break;
			tws_feat("the challenge holds life at 4 containers", f.hp <= 4 * Container_AMT, "hp=" + string(f.hp) + "  (4 containers = " + string(4 * Container_AMT) + ")");
			global.tws_lives0 = max(global.pc_lives, 3);
			global.pc_lives   = global.tws_lives0;       // the death must land on NEXT LIFE, not GAME OVER
			global.tws_death_stage = 1;                  // harness invulnerability off
			global.tws_saw_death   = false;
			tws_kill();
			tws_stage(53);
			break;

		case 53:
			if (!global.tw_challenge && global.tws_chal_lost == "") global.tws_chal_lost = "switched off in " + room_get_name(room) + ", dungeon_num=" + string(g.dungeon_num);
			if (room == rmB_Death || !instance_exists(global.pc)) global.tws_saw_death = true;
			if (!global.tws_saw_death && global.tws_et < 600) break;
			if (!global.tws_saw_death) { tws_log("FAIL  [edge]  !challenge test: Link never died (10 s)"); global.tws_death_stage = 0; tws_stage(3); break; }
			tws_stage(54);
			break;

		case 54:
			if (!global.tw_challenge && global.tws_chal_lost == "") global.tws_chal_lost = "switched off in " + room_get_name(room) + ", dungeon_num=" + string(g.dungeon_num);
			if (!tws_live()) { global.tws_et = 0; break; }
			if (global.tws_et < 90) break;
			var _ekeep = 0;
			for (var _eki = 0; _eki < array_length(global.tw_active); _eki++)
			{   var _eke = global.tw_active[_eki]; if (is_struct(_eke) && variable_struct_exists(_eke, "keep_on_death") && _eke.keep_on_death) _ekeep++;  }
			tws_feat("!challenge is still on after the death", global.tw_challenge && global.tw_flip && _ekeep == 1 && f.hp <= 4 * Container_AMT,
			         "new life in " + g.rm_name + " (palace " + string(g.dungeon_num) + ")  lives " + string(global.tws_lives0) + " -> " + string(global.pc_lives)
			         + "  challenge=" + string(global.tw_challenge) + " flip=" + string(global.tw_flip) + " entries=" + string(_ekeep) + " hp=" + string(f.hp)
			         + ((global.tws_chal_lost == "") ? "" : "   " + global.tws_chal_lost));
			tws_shot("challenge_after_death");
			global.tws_death_stage = 0;                  // invulnerable again
			if (!tws_warp("_TownA_01")) { tws_log("FAIL  [edge]  !challenge test: no exit found for _TownA_01"); tws_stage(3); break; }
			tws_stage(55);
			break;

		case 55:
			if (!tws_live()) { global.tws_et = 0; break; }
			if (global.tws_et < 120) break;
			tws_feat("!challenge ends when the palace is left", g.dungeon_num <= 0 && !global.tw_challenge && !global.tw_flip && array_length(global.tw_active) == 0,
			         "now in " + g.rm_name + "  challenge=" + string(global.tw_challenge) + " flip=" + string(global.tw_flip) + " active=" + string(array_length(global.tw_active)));
			tw_effects_clear_all(false, false);
			tws_stage(3);
			break;

		case 3:
			// the two new option rows, worked the way a player works them
			if (global.tws_et < 10 && !tws_live()) { global.tws_et = 0; break; }
			var _ekJ = (Input.Key_jump  > 0) ? Input.Key_jump  : Input.Key_jump_alt;
			var _ekR = (Input.Key_right > 0) ? Input.Key_right : Input.Key_right_alt;
			if (global.tws_et == 10)
			{
				tws_log("---- option rows by key press, in " + g.rm_name + "  (window has focus: " + string(window_has_focus()) + ")");
				with (_eom)
				{
					anim_frame = 0; MainOption = 0; draw_rows_count = 0;
					gui_state_backup = g.gui_state;
					g.gui_state      = g.gui_state_OPTIONS;
					menu_state        = menu_state_MAIN;
					InputConfigState  = InputConfigState_MAIN;
					InputConfigOption = InputConfigOption_RIGHT;
					timer = 0;
					sub_state = sub_state_OPENING1;
				}
			}
			if (global.tws_et == 90)  { with (_eom) { Other_state = Other_state_MAIN; menu_state = menu_state_OTHER; Other_cursor = Other_DEATH_COUNTER; timer = 0; } }
			if (global.tws_et == 110) { global.tws_dc0 = global.dbg_death_counter_show; keyboard_key_press(_ekJ); }
			if (global.tws_et == 113) keyboard_key_release(_ekJ);
			if (global.tws_et == 135)
			{
				tws_feat("DEATH COUNTER row: the jump key flips it", global.dbg_death_counter_show != global.tws_dc0, string(global.tws_dc0) + " -> " + string(global.dbg_death_counter_show));
				with (_eom) { menu_state = menu_state_TWITCH; Twitch_cursor = Twitch.USER_COOLDOWN; timer = 0; }
				global.tw_user_cooldown_frames = 1800;
			}
			if (global.tws_et == 155) keyboard_key_press(_ekR);
			if (global.tws_et == 158) keyboard_key_release(_ekR);
			if (global.tws_et == 180)
			{
				tws_feat("CHATTER COOLDOWN row: one press right adds 5 s", global.tw_user_cooldown_frames == 2100, "1800 frames -> " + string(global.tw_user_cooldown_frames));
				tws_shot("menu_twitch_cooldown_35s");
				// what the second boot (flag text "edge2") must read back from the two files
				var _exh = file_text_open_write(working_directory + "_tws_edge_expect.txt");
				file_text_write_string(_exh, string(real(global.dbg_death_counter_show)) + "," + string(global.tw_user_cooldown_frames));
				file_text_close(_exh);
				with (_eom) { menu_state = menu_state_MAIN; timer = 0; sub_state = sub_state_CLOSING1; }
			}
			if (global.tws_et == 270)
			{
				tws_feat("the options menu closed again", g.gui_state == g.gui_state_NONE, "gui_state=" + string(g.gui_state));
				global.tw_user_cooldown_frames = 0;
				global.tws_fs0    = window_get_fullscreen();
				global.tws_fs_seq = global.tws_fs0 ? ["tog", "tog", "esc"] : ["tog", "esc", "tog"]; // the Escape check needs fullscreen; end as we started
				global.tws_fs_i   = 0;
				tws_log("---- fullscreen keys (started " + (global.tws_fs0 ? "fullscreen" : "windowed") + ")");
				tws_stage(4);
			}
			break;

		case 4:
			if (global.tws_fs_i >= array_length(global.tws_fs_seq))
			{
				tws_feat("the window is back the way it started", window_get_fullscreen() == global.tws_fs0, "fullscreen=" + string(window_get_fullscreen()));
				tws_stage(60);
				break;
			}
			if (global.tws_fs_seq[global.tws_fs_i] == "tog")
			{
				if (global.tws_et == 1)  { global.tws_fs_a = window_get_fullscreen(); keyboard_key_press(vk_alt); }
				if (global.tws_et == 3)  keyboard_key_press(vk_enter);
				if (global.tws_et == 6)  keyboard_key_release(vk_enter);
				if (global.tws_et == 8)  keyboard_key_release(vk_alt);
				if (global.tws_et == 60)
				{
					tws_feat("Alt+Enter: " + (global.tws_fs_a ? "fullscreen -> window" : "window -> fullscreen") + ", and no pause menu", window_get_fullscreen() != global.tws_fs_a && g.gui_state == g.gui_state_NONE,
					         "fullscreen " + string(global.tws_fs_a) + " -> " + string(window_get_fullscreen()) + "  gui_state=" + string(g.gui_state));
					global.tws_fs_i++;
					tws_stage(4);
				}
			}
			else
			{
				if (global.tws_et == 1)  keyboard_key_press(vk_escape);
				if (global.tws_et == 4)  keyboard_key_release(vk_escape);
				if (global.tws_et == 50)
				{
					tws_feat("Escape in fullscreen opens the quit menu and stays fullscreen", window_get_fullscreen() && g.gui_state == g.gui_state_QUIT_APP,
					         "fullscreen=" + string(window_get_fullscreen()) + "  gui_state=" + string(g.gui_state) + " (quit menu = " + string(g.gui_state_QUIT_APP) + ")");
					tws_shot("fullscreen_escape_quitmenu");
				}
				if (global.tws_et == 60) keyboard_key_press(vk_escape);
				if (global.tws_et == 63) keyboard_key_release(vk_escape);
				if (global.tws_et == 110)
				{
					tws_feat("Escape again closes the quit menu, still fullscreen", window_get_fullscreen() && g.gui_state == g.gui_state_NONE,
					         "fullscreen=" + string(window_get_fullscreen()) + "  gui_state=" + string(g.gui_state));
					global.tws_fs_i++;
					tws_stage(4);
				}
			}
			break;

		case 60:
			// back into the palace for the last death: the challenge has to END at a game over
			// (it only rides through the death and next-life screens), or the flip would follow
			// the player to the continue screen and the title
			if (!tws_live()) { global.tws_et = 0; break; }
			tw_effects_clear_all(false, false);
			if (!tws_warp("_PalcA_01")) tws_log("   (no exit found for _PalcA_01: the last-life test runs here, without the challenge)");
			tws_stage(6);
			break;

		case 6:
			// last life, with a chatter to blame: the KILLED BY plate, then chat's last word on
			// the game-over screen. Both are GAME TOASTS, OFF by default: switched on for this.
			if (global.tws_et <= 120 && !tws_live()) { global.tws_et = 0; break; } // settle in the palace first; after the kill nothing is "live"
			if (global.tws_et < 120) break;
			if (global.tws_et == 120)
			{
				tws_log("---- last life in " + g.rm_name + ": KILLED BY plate, then the game-over callout");
				variable_struct_set(global.tw_toast_secs, "game", 4);
				global.tws_rl_on = true;
				global.tw_rl     = true;
				tws_say("challenge");
				global.tws_chal_go = global.tw_challenge;
				global.tw_toasts = [];
				var _ekt = tws_line("tstkiller", "!swarm 3");
				tws_log("   " + _ekt + "   (last hurter '" + string(global.tw_last_hurter) + "')");
				global.pc_lives = 1;
				global.tws_death_stage = 1;
				global.tws_kplate = "";
				global.tws_gplate = "";
				global.tws_go_t   = -1;
				tws_kill();
			}
			if (global.tws_et > 120)
			{
				if (global.tws_kplate == "") global.tws_kplate = tws_plate("KILLED BY");
				for (var _egi = 0; _egi < array_length(global.tw_toasts); _egi++)
				{   var _egt = global.tw_toasts[_egi].title; if (array_contains(["GG", "EZ", "WELL PLAYED.", "THAT WAS FUN!", "REMATCH!", "ONE. MORE. GAME.", "WHAT A GAME!", "NICE MOVES.", "EVERYBODY DANCE!"], _egt)) global.tws_gplate = _egt;  }
				if (room == rmB_GameOver && global.tws_go_t < 0) global.tws_go_t = global.tws_et;
				if ((global.tws_go_t >= 0 && global.tws_et >= global.tws_go_t + 60) || global.tws_et > 1500)
				{
					var _ekills = tw_kills_top(5);
					tws_feat("the game went to GAME OVER on the last life", room == rmB_GameOver, "room " + room_get_name(room) + "  lives=" + string(global.pc_lives));
					tws_feat("death plate names the chatter, the verb and the tally", string_pos("TSTKILLER", global.tws_kplate) > 0 && string_pos("!SWARM  FIRST BLOOD", global.tws_kplate) > 0, (global.tws_kplate == "") ? "(no plate)" : global.tws_kplate);
					tws_feat("the kill is on the !kills board", string_pos("tstkiller x1", _ekills) > 0, (_ekills == "") ? "(nobody)" : _ekills);
					tws_feat("GG / EZ callout on the game-over screen", global.tws_gplate != "", (global.tws_gplate == "") ? "(no plate)" : global.tws_gplate);
					if (global.tws_chal_go) tws_feat("a game over ends the challenge (no mirrored continue screen or title)", !global.tw_challenge && !global.tw_flip,
					                                 "challenge=" + string(global.tw_challenge) + " flip=" + string(global.tw_flip));
					else tws_log("   (the challenge was not on for the last life: its game-over check did not run)");
					tws_shot("gameover_callout");
					// leave nothing behind
					var _enames = ["tstchatter", "tstrich", "tstkiller"];
					for (var _eni = 0; _eni < array_length(_enames); _eni++)
					{
						if (variable_global_exists("tw_points")      && ds_exists(global.tw_points,      ds_type_map)) ds_map_delete(global.tw_points,      _enames[_eni]);
						if (variable_global_exists("tw_points_seen") && ds_exists(global.tw_points_seen, ds_type_map)) ds_map_delete(global.tw_points_seen, _enames[_eni]);
						if (variable_global_exists("tw_points_rate") && ds_exists(global.tw_points_rate, ds_type_map)) ds_map_delete(global.tw_points_rate, _enames[_eni]);
					}
					global.tw_points_dirty = global.tws_edge0.dirty;
					variable_struct_set(global.tw_toast_secs, "game", global.tws_edge0.game);
					tws_finish("edge only");
					exit;
				}
			}
			break;
		}
		break;

	case "edge2":
		// Second boot of the edge run: what the first boot changed through the real menu rows
		// has to come back from UserPreferences.txt and twitch_config.txt.
		if (!tws_live()) { global.tws_t = 0; exit; }
		if (global.tws_t == 30)
		{
			var _xexp = "";
			if (file_exists("_tws_edge_expect.txt"))
			{
				var _xh = file_text_open_read(working_directory + "_tws_edge_expect.txt");
				_xexp = file_text_read_string(_xh);
				file_text_close(_xh);
				file_delete(working_directory + "_tws_edge_expect.txt");
			}
			var _xp = string_split(_xexp, ",");
			if (array_length(_xp) < 2) { tws_log("FAIL  [edge2]  no _tws_edge_expect.txt -- the edge run did not reach the option rows"); tws_finish("edge2 only"); exit; }
			tws_log("---- after a restart");
			twitch_irc_load_config(); // the harness zeroes the cooldown every frame: read the file again, now
			tws_feat("DEATH COUNTER setting survives a restart", real(global.dbg_death_counter_show) == real(_xp[0]), "saved " + _xp[0] + ", booted with " + string(real(global.dbg_death_counter_show)));
			tws_feat("CHATTER COOLDOWN setting survives a restart", global.tw_user_cooldown_frames == real(_xp[1]), "saved " + _xp[1] + " frames, booted with " + string(global.tw_user_cooldown_frames));
			global.dbg_death_counter_show = true; // for the screenshot
		}
		if (global.tws_t == 70) tws_shot("hud_deathcounter_after_restart");
		if (global.tws_t >= 80) { tws_finish("edge2 only"); exit; }
		break;

	case "shots":
		/* Flag text "shots" (12-29, _scripts/shots_github/take_shots.py): 30 quiet seconds for /warp + /dev/shot, then the title with its logo. */
		global.tws_prog = 0;
		global.tws_et++;
		if (global.tws_et == 1) { global.tws_zone_label = "shots"; tws_log("IDLE window open"); }
		if (global.tws_et == 1800) goto_title_rm();
		if (global.tws_et == 3300) { tws_shot("title"); tws_finish("shots"); }
		break;

	case "zone_start":
		var _zs = tws_zones();
		if (global.tw_selftest_mode == "death") global.tws_zi = array_length(_zs);            // death test only
		// "pick:spawn goriya,swarm,catslap" = just those zone rows, in that order, town zone only.
		// For bisecting a row that passes alone and fails after other verbs.
		var _pickow = (string_pos("pickow:", global.tw_selftest_mode) == 1); // 11-09: same, overworld zone only
		var _pick = (string_pos("pick:", global.tw_selftest_mode) == 1) || _pickow;
		if (_pickow && global.tws_zi == 0) { global.tws_zi = array_length(_zs) - 1; global.tws_death_stage = 3; }
		if ((global.tw_selftest_mode == "zones" || global.tw_selftest_mode == "splash" || global.tw_selftest_mode == "tangia" || _pick) && global.tws_zi == 0) global.tws_zi = 1; // skip the full matrix
		if (global.tws_zi >= array_length(_zs))
		{
			if (global.tws_death_stage >= 3) { tws_finish("complete"); exit; }
			tws_go("death");
			break;
		}
		var _z = _zs[global.tws_zi];
		// The death test needs a side-scroll room, and the harness warp does not take from the
		// overworld (full run 2026-10-01: the test never started, STUCK 60s). So it runs just
		// BEFORE the overworld zone, from the cave zone's room, and the overworld goes last.
		if (_z[1] == "OW" && global.tws_death_stage == 0) { tws_go("death"); break; }
		global.tws_zone_label = _z[0];
		global.tws_cases      = (_z[2] == "all") ? tw_selftest_cases() : tws_zone_cases();
		if (global.tw_selftest_mode == "splash" || global.tw_selftest_mode == "tangia" || _pick)
		{   // quick look at one family only (MK2 splash / Tangia verbs): town zone, no death test
			if (global.tws_zi >= 2 && !_pickow) { tws_finish((_pick ? "pick" : global.tw_selftest_mode) + " only"); exit; }
			var _tag = (global.tw_selftest_mode == "splash") ? "MK2" : "TANGIA";
			var _mk = [];
			if (_pick)
			{
				var _want = string_split(string_delete(global.tw_selftest_mode, 1, _pickow ? 7 : 5), ",");
				for (var _wi = 0; _wi < array_length(_want); _wi++)
				{
					var _wv = string_trim(_want[_wi]);
					for (var _mi = 0; _mi < array_length(global.tws_cases); _mi++)
					{   if (global.tws_cases[_mi][0] == _wv || global.tws_cases[_mi][1] == _wv) { array_push(_mk, global.tws_cases[_mi]); break; }  }  // name, or the row kind (pick:catslapcucco)
				}
			}
			else
			{
				for (var _mi = 0; _mi < array_length(global.tws_cases); _mi++)
				{   if (string_pos(_tag, global.tws_cases[_mi][2]) > 0) array_push(_mk, global.tws_cases[_mi]);  }
			}
			global.tws_cases = _mk;
		}
		global.tws_ci         = 0;
		tw_effects_clear_all(false, false);
		if (_z[1] == "")
		{
			tws_log("---- zone " + _z[0] + " (" + g.rm_name + "), " + string(array_length(global.tws_cases)) + " verbs");
			tws_go("prep");
		}
		else if (tws_warp(_z[1]))
		{
			tws_log("---- zone " + _z[0] + " -> warp " + _z[1] + ", " + string(array_length(global.tws_cases)) + " verbs");
			tws_go("zone_wait");
		}
		else
		{
			tws_log("FAIL  zone " + _z[0] + ": no exit found for " + _z[1]);
			global.tws_zi++;
			tws_go("zone_start");
		}
		break;

	case "zone_wait":
		if (!tws_live()) { global.tws_t = 0; exit; }
		if (global.tws_t < 120) exit; // settle after the room change
		tws_log("   now in " + g.rm_name + " (type " + g.room_type + ")  view " + string(viewW()) + "x" + string(viewH())
		      + " at " + string(viewXL()) + "," + string(viewYT()));
		tws_shot("arrive");
		tws_go("prep");
		break;

	case "prep":
		if (global.tws_t == 1)
		{
			tw_effects_clear_all(false, false);
			global.tw_swarm_queue    = [];
			global.tw_help_timer     = 0;
			global.tw_toast          = "";
			global.tw_toast_timer    = 0;
			global.tw_irc_last_cmd   = -999999;
			global.tw_fz_toast_frame = -1000;
			if (instance_exists(f)) adjust_stat(9999, 9999);
		}
		var _splash_busy = (variable_global_exists("tw_splash_spr") && global.tw_splash_spr >= 0)
		                || (variable_global_exists("tw_splash_queue") && is_array(global.tw_splash_queue)
		                    && array_length(global.tw_splash_queue) > 0);
		if (!tws_live() || _splash_busy) { global.tws_t = 2; exit; }
		if (global.tws_t < 30) exit;
		if (global.tws_ci >= array_length(global.tws_cases))
		{
			global.tws_zi++;
			tws_go("zone_start");
			break;
		}
		global.tws_b = { lock : g.pc_lock, cucco : pc_is_cucco(), room : room, x : global.pc.x, y : global.pc.y };
		tws_go("fire");
		break;

	case "fire":
		var _c = global.tws_cases[global.tws_ci];
		global.tw_toast = ""; global.tw_toast_timer = 0; global.tw_apply_refused = false;
		if (_c[1] == "denyseq")
		{   // the chain depends on state carried between steps, so it runs within ONE frame
			var _A6 = PC_LOCK_JUMP | PC_LOCK_ATK1 | PC_LOCK_ATK2 | PC_LOCK_ATK3 | PC_LOCK_ATK4 | PC_LOCK_SPEL;
			var _steps = [["deny all", "all"], ["undeny jump", "nojump"], ["deny off", "none"], ["undeny", "noop"]];
			var _sok = true, _sd = "";
			for (var _si = 0; _si < array_length(_steps); _si++)
			{
				global.tw_toast = ""; global.tw_toast_timer = 0; global.tw_apply_ok = false;
				global.tw_irc_last_cmd = -999999;
				tws_say(_steps[_si][0]);
				var _h = 0;
				for (var _dj = 0; _dj < array_length(global.tw_active); _dj++)
				{   var _dd = global.tw_active[_dj]; if (variable_struct_exists(_dd, "deny")) _h |= _dd.bits;  }
				var _pass = false;
				switch (_steps[_si][1])
				{
					case "all":    _pass = (_h & _A6) == _A6; break;
					case "nojump": _pass = (_h & PC_LOCK_JUMP) == 0 && (_h & PC_LOCK_SPEL) != 0; break;
					case "none":   _pass = (_h == 0); break;
					case "noop":   _pass = (_h == 0) && !global.tw_apply_ok && string_pos("nothing is denied", string(global.tw_toast)) > 0; break;
				}
				if (!_pass) _sok = false;
				_sd += "  [" + _steps[_si][0] + ": " + (_pass ? "ok" : "BAD") + " held=" + string(_h) + "]";
			}
			global.tws_row = (_sok ? "PASS" : "FAIL") + "  [denyseq]" + _sd;
			tws_go("during");
			break;
		}
		if (_c[1] == "boulder" && variable_global_exists("tw_boulders") && array_length(global.tw_boulders) > 0)
			tws_log("   (harness: " + string(tw_boulder_restore()) + " rocks of the !ambush row before this one taken away)"); // else: "no room", rightly
		if (_c[1] == "flute")
		{   // fresh clock; on the map with no town visited yet (pickow skips the town zone) lend it Ruto for this row
			global.tw_flute_next = 0; global.tw_flute_pending = undefined; global.tw_flute_last_town = ""; global.tw_flute_last_owrc = -1;
			global.tws_fl_lent = false;
			if (g.room_type == "C" && array_length(tw_flute_towns()) == 0)
			{   f.dm_quests[? STR_Warp + STR_Qualified + STR_Ruto] = 1; global.tws_fl_lent = true;  }
		}
		if (_c[1] == "catslapcucco2")
		{   // tier 2: chat !arise gives the tier-2 bird when the player has earned it; fake "earned" for this row only
			global.tws_t2_save = [g.CuccoSpell2_Acquired, g.CuccoSpell2_Option];
			g.CuccoSpell2_Acquired = 1; g.CuccoSpell2_Option = 1;
		}
		if (_c[1] == "catslapcucco" || _c[1] == "catslapcucco2")
		{   // 11-08: turn Link into a chicken in the SAME frame, then slap (the harness clears effects between rows)
			global.tw_irc_last_cmd = -999999;
			tws_say("arise");
			global.tws_cs_cucco = pc_is_cucco();
			global.tws_cs_t2 = g.CuccoSpell2_Active;
			global.tw_toast = ""; global.tw_toast_timer = 0; global.tw_apply_refused = false;
			global.tw_irc_last_cmd = -999999;
		}
		tws_say(_c[0]);
		var _ok = false, _got = string(global.tw_toast), _expect = _c[1];
		var _held = 0;
		for (var _di = 0; _di < array_length(global.tw_active); _di++)
		{   var _de = global.tw_active[_di]; if (variable_struct_exists(_de, "deny")) _held |= _de.bits;  }
		var _all6 = PC_LOCK_JUMP | PC_LOCK_ATK1 | PC_LOCK_ATK2 | PC_LOCK_ATK3 | PC_LOCK_ATK4 | PC_LOCK_SPEL;
		var _tst  = (global.tw_toast_timer > 0 && string_pos("unknown:", _got) == 0);
		switch (_expect)
		{
			case "denyall":    _ok = _tst && (_held & _all6) == _all6; break;
			case "denynojump": _ok = _tst && (_held & PC_LOCK_JUMP) == 0 && (_held & PC_LOCK_SPEL) != 0; break;
			case "denynone":   _ok = _tst && _held == 0; break;
			case "denynoop":   _ok = _tst && _held == 0 && !global.tw_apply_ok && string_pos("nothing is denied", _got) > 0; break;
			case "arise":      _ok = _tst && (pc_is_cucco() || string_pos("OFF", _got) > 0)
			                        && (!pc_is_cucco() || !(g.CuccoSpell2_Acquired && g.CuccoSpell2_Option) || g.CuccoSpell2_Active); break;
			case "toast":      _ok = _tst; break;
			case "ambush":
			{
				var _owc = (g.room_type == "C" && instance_exists(global.OVERWORLD));
				var _bl = 0, _btm = 0;
				if (_owc) with (global.OVERWORLD) for (var _bi = 0; _bi < ds_grid_width(dg_enc_inst); _bi++) if (dg_enc_inst[#_bi,0]) { _bl++; _btm = max(_btm, dg_enc_inst[#_bi,ENC_INST_TMR_IDX]); }
				_ok = _tst && (_owc ? (string_pos("AMBUSH!", _got) > 0 && _bl >= 4 && _btm >= 80) : (string_pos("only works on the overworld", _got) > 0 || string_pos("no blobs indoors", _got) > 0));
				tws_log("   ambush: overworld=" + string(_owc) + " blobs=" + string(_bl) + " longest timer=" + string(_btm) + " ticks");
				break;
			}
			case "prison":
			{
				// Runs the whole prison inside this one frame: the wave logic only counts its own steps.
				var _pr_ok_room = (g.room_type == "A" && !instance_exists(Boss));
				if (!_pr_ok_room)
				{
					_ok = _tst && (string_pos("needs a battle screen", _got) > 0 || string_pos("no prison in a boss room", _got) > 0);
					tws_log("   prison: refused here as expected? " + string(_ok) + "  room_type=" + g.room_type + " boss=" + string(instance_exists(Boss)));
					global.tw_prison_next = 0;
					break;
				}
				var _pr_on = variable_global_exists("tw_prison_on") && global.tw_prison_on;
				// exits: everything but a plain pit must be held shut
				var _ex_n = 0, _ex_blk = 0, _ex_pit = 0;
				with (Exit) { _ex_n++; if (tw_prison_blocks_exit(id)) _ex_blk++; else _ex_pit++; }
				// wall: push Link past the right edge, one step must pull him back in
				var _pr_x0 = global.pc.x;
				set_xy(global.pc, cam_xr_max() + 20, global.pc.y);
				tw_prison_step();
				var _pr_wall = (global.pc.x <= cam_xr_max() - 8);
				set_xy(global.pc, _pr_x0, global.pc.y);
				// waves: step until it ends, killing each wave as it lands
				var _pr_waves = 0, _pr_mobs = "", _pr_fast3 = false, _pr_fast_early = false, _pr_steps = 0, _pr_end = false;
				while (_pr_steps < 2000)
				{
					_pr_steps++;
					if (!tw_prison_step()) { _pr_end = true; break; }
					var _pp = global.tw_prison;
					if (_pp.wave > _pr_waves)
					{
						_pr_waves = _pp.wave;
						_pr_mobs += " w" + string(_pp.wave) + "=" + string(array_length(_pp.ids));
						for (var _pk = 0; _pk < array_length(_pp.ids); _pk++) if (instance_exists(_pp.ids[_pk])) _pr_mobs += ":" + object_get_name(_pp.ids[_pk].object_index) + "v" + string(_pp.ids[_pk].ver);
						if (_pp.wave >= 3) _pr_fast3 = global.tw_prison_fast; else if (global.tw_prison_fast) _pr_fast_early = true;
						for (var _pk2 = 0; _pk2 < array_length(_pp.ids); _pk2++) if (instance_exists(_pp.ids[_pk2])) instance_destroy(_pp.ids[_pk2]);
					}
				}
				// retire the tw_active entry the way the tick would
				for (var _pa = 0; _pa < array_length(global.tw_active); _pa++) { var _pe = global.tw_active[_pa]; if (variable_struct_exists(_pe, "verb") && _pe.verb == "prison") _pe.frames = 1; }
				tw_prison_end();
				var _pr_free = !global.tw_prison_on;
				// cooldown: a second prison right away is refused, chat-wide
				global.tw_toast = ""; global.tw_toast_timer = 0; global.tw_irc_last_cmd = -999999;
				tws_say("prison");
				var _pr_cd = (string_pos("prison cooldown", string(global.tw_toast)) > 0) && !global.tw_prison_on;
				global.tw_prison_next = 0;
				_ok = _tst && _pr_on && string_pos("PRISON!", _got) > 0 && _ex_blk == _ex_n - _ex_pit && _pr_wall
				   && _pr_end && _pr_waves == 3 && _pr_fast3 && !_pr_fast_early && _pr_free && _pr_cd;
				tws_log("   prison: on=" + string(_pr_on) + " exits=" + string(_ex_n) + " held=" + string(_ex_blk) + " pit-open=" + string(_ex_pit)
				      + " wall=" + string(_pr_wall) + " waves=" + string(_pr_waves) + _pr_mobs + " fast@3=" + string(_pr_fast3)
				      + " fast-early=" + string(_pr_fast_early) + " ended=" + string(_pr_end) + " steps=" + string(_pr_steps)
				      + " free=" + string(_pr_free) + " cooldown-refusal=" + string(_pr_cd));
				break;
			}
			case "boulder":
			{
				var _bow = (g.room_type == "C" && instance_exists(global.OVERWORLD));
				if (!_bow) { _ok = _tst && string_pos("only drop on the overworld", _got) > 0; tws_log("   boulder: off the map, refused=" + string(_ok)); break; }
				var _bl = global.tw_boulders, _bn = array_length(_bl), _bgood = 0, _bkey = 0;
				with (global.OVERWORLD)
				{
					for (var _bi = 0; _bi < _bn; _bi++)
					{
						var _bb = _bl[_bi];
						if (dg_solid[# _bb.c, _bb.r] == OST_SOLID1 && (dg_tsrc[# _bb.c, _bb.r] & $FF) == TSRC_BOUL01) _bgood++;
						if (dm[? _bb.ukey] == _bb.tsrc) _bkey++;
					}
				}
				var _bdir = global.OVERWORLD.pc_dir, _bpc = global.OVERWORLD.pcrc;
				_ok = _tst && string_pos("BOULDER!", _got) > 0 && _bn >= 1 && _bgood == _bn && _bkey == _bn;
				global.tws_bo_wait = _ok; // "during" shoots the wall, then restores and grades the restore
				var _bcells = "";
				for (var _bi4 = 0; _bi4 < _bn; _bi4++) _bcells += " " + string(_bl[_bi4].c) + "," + string(_bl[_bi4].r);
				tws_log("   boulder: link=" + string(_bpc & $FF) + "," + string((_bpc >> 8) & $FF) + " dir=" + string(_bdir) + " placed=" + string(_bn) + " cells:" + _bcells
				      + " solid+tile ok=" + string(_bgood) + " hammer-key ok=" + string(_bkey));
				break;
			}
			case "flute":
			{
				var _fow = (g.room_type == "C" && instance_exists(global.OVERWORLD));
				var _ftowns = array_length(tw_flute_towns());
				if (!_fow)
				{
					_ok = _tst && ((string_pos("QUEUED", _got) > 0 && is_struct(global.tw_flute_pending)) || (_ftowns == 0 && string_pos("hasn't been in a town", _got) > 0));
					tws_log("   flute: off the map, queued=" + string(is_struct(global.tw_flute_pending)) + " towns visited=" + string(_ftowns));
					global.tw_flute_pending = undefined; global.tw_flute_next = 0;
					break;
				}
				var _fst = global.OVERWORLD.Warp_state, _fww = global.OVERWORLD.Warp_is_warping;
				_ok = _tst && (string_pos("FLUTE!", _got) > 0 || string_pos("next stop: ", _got) > 0) && _fst == global.OVERWORLD.Warp_state_FLUTE && _fww;
				global.tws_fl_wait = _ok; // "during" waits for the landing and grades it
				tws_log("   flute: towns visited=" + string(_ftowns) + " warp_state=" + string(_fst) + " locked=" + string(_fww) + " going to " + string(global.tw_flute_last_town));
				break;
			}
			case "catslapcucco":
			case "catslapcucco2":
			case "catslap":    _ok = _tst; global.tws_cs_x0 = global.pc.x; global.tws_cs_hp0 = f.hp; global.tws_cs_maxd = 0;
			                   global.tws_cs_f = 0; global.tws_cs_cucco85 = -1; global.tws_cs_cs0 = variable_instance_exists(global.pc, "cs") ? global.pc.cs : -1; global.tws_cs_maxh = 0; break; // graded in "after" on PEAK displacement
			case "silent":     _ok = (global.tw_toast_timer <= 0 || _got == ""); break;
			case "mean":       _ok = (string_pos("did you mean", _got) > 0 || string_pos("? close. !", _got) > 0); break;
			case "nomatch":    _ok = (string_pos("no match", _got) > 0 || string_pos("wrong jukebox", _got) > 0); break;
		}
		global.tws_row = (_ok ? "PASS" : "FAIL") + "  [" + _expect + "]  " + _c[0] + "  ->  "
		               + ((_got == "") ? "(no toast)" : _got) + ((_c[2] == "") ? "" : "   (" + _c[2] + ")");
		tws_go("during");
		break;

	case "during":
		var _cd = global.tws_cases[global.tws_ci];
		// LATE rows: the finisher art starts ~1.3 s after the FLAWLESS VICTORY text, so shoot at 3.5 s
		if (global.tws_t < ((string_pos("LATE", _cd[2]) > 0) ? 210 : 40)) exit;
		if (_cd[1] == "boulder" && variable_global_exists("tws_bo_wait") && global.tws_bo_wait)
		{
			global.tws_bo_wait = false;
			tws_shot("boulder_wall");
			var _bsnap = [];
			for (var _bi2 = 0; _bi2 < array_length(global.tw_boulders); _bi2++) array_push(_bsnap, global.tw_boulders[_bi2]);
			var _brest = tw_boulder_restore(), _bback = 0;
			with (global.OVERWORLD)
			{
				for (var _bi3 = 0; _bi3 < array_length(_bsnap); _bi3++)
				{
					var _bs = _bsnap[_bi3];
					if (dg_tsrc[# _bs.c, _bs.r] == _bs.tsrc && dg_solid[# _bs.c, _bs.r] == _bs.solid && dm[? _bs.ukey] == _bs.uold) _bback++;
				}
				Overworld_refresh_tiles(((pcrc & $FF) << SHIFT) + (T_SIZE >> 1) - DRAW_W_, (((pcrc >> 8) & $FF) << SHIFT) + (T_SIZE >> 1) - DRAW_H_);
			}
			var _bfine = (_brest == array_length(_bsnap) && _bback == array_length(_bsnap) && _brest > 0);
			// seal guard (no hammer): the start island is a 2x3 sand pocket, palace at 63,91, bridge out at 64,91.
			// From the sand at 62,91: block the column 64 and the palace -> no way out; block only column 64 -> the palace.
			if (instance_exists(global.OVERWORLD) && global.OVERWORLD.pcrc == ((91 << 8) | 63))
			{
				var _spc = global.OVERWORLD.pcrc;
				global.OVERWORLD.pcrc = (91 << 8) | 62;
				var _sealed = !tw_boulder_way_out([[64,90],[64,91],[64,92],[63,91]]);
				var _open   =  tw_boulder_way_out([[64,90],[64,91],[64,92]]);
				global.OVERWORLD.pcrc = _spc;
				if (!(_sealed && _open)) _bfine = false;
				global.tws_row += "   seal-guard: boxed-in=" + string(_sealed) + " palace-reachable=" + string(_open);
			}
			if (!_bfine) global.tws_row = string_replace(global.tws_row, "PASS", "FAIL");
			global.tws_row += "   restored=" + string(_brest) + " back-as-before=" + string(_bback);
		}
		if (_cd[1] == "flute" && variable_global_exists("tws_fl_wait") && global.tws_fl_wait)
		{   // the whole warp: tune, spin, black screen, landing (~8 s)
			if (instance_exists(global.OVERWORLD) && global.OVERWORLD.Warp_state != 0 && global.tws_t < 1500) exit;
			global.tws_fl_wait = false;
			var _fland = instance_exists(global.OVERWORLD) && global.OVERWORLD.Warp_state == 0 && global.OVERWORLD.pcrc == global.tw_flute_last_owrc && g.room_type == "C";
			if (!_fland) global.tws_row = string_replace(global.tws_row, "PASS", "FAIL");
			global.tws_row += "   landed=" + string(_fland) + " after " + string(global.tws_t) + " frames";
			tws_shot("flute_landed");
			if (global.tws_fl_lent) { ds_map_delete(f.dm_quests, STR_Warp + STR_Qualified + STR_Ruto); global.tws_fl_lent = false; }
		}
		tws_log(global.tws_row);
		if (string_pos("SHOT", _cd[2]) > 0) tws_shot(tw_slug(_cd[0]) + "_during");
		tws_go("expire");
		break;

	case "expire":
		// 2.1.10: !music plays the whole track by design (minutes, not the 5 s effect window). Stop
		// it here the way its own restore would, so the 35 s rule and the leak check grade the
		// verb's cleanup, not the length of the song.
		var _ce = global.tws_cases[global.tws_ci];
		if (string_pos("music", _ce[0]) == 1 && is_array(global.tw_active))
		{
			var _stopped = 0;
			for (var _mi = array_length(global.tw_active) - 1; _mi >= 0; _mi--)
			{
				var _me = global.tw_active[_mi];
				if (is_struct(_me) && variable_struct_exists(_me, "verb") && _me.verb == "music")
				{   if (variable_struct_exists(_me, "restore")) _me.restore(); array_delete(global.tw_active, _mi, 1); _stopped++;  }
			}
			if (_stopped > 0) tws_log("   (music plays the whole track by design -- stopped by the harness)");
		}
		// 11-21: a chat spell lasts the whole screen, like a real cast (twitch_apply "spell"). Same treatment: it must
		// still be there now, then its own restore ends it and the leak check grades that.
		if (is_array(global.tw_active)) for (var _si2 = array_length(global.tw_active) - 1; _si2 >= 0; _si2--)
		{
			var _se = global.tw_active[_si2];
			if (!is_struct(_se) || !variable_struct_exists(_se, "bit") || _se.frames < 7200) continue;
			var _s0 = (g.spells_active & _se.bit) != 0;
			_se.restore(); array_delete(global.tw_active, _si2, 1);
			var _s1 = (g.spells_active & _se.bit) != 0;
			tws_log(((_s0 && _s1 == _se.was_act) ? "PASS" : "FAIL") + "  [spell]  " + _ce[0] + " lasts the screen, its restore ends it: on=" + string(_s0) + " after=" + string(_s1));
		}
		var _n = tws_active_count();
		var _splash = (variable_global_exists("tw_splash_spr") && global.tw_splash_spr >= 0)
		           || (variable_global_exists("tw_flash_timer") && global.tw_flash_timer > 0);
		if ((_n > 0 || _splash) && global.tws_t < 2100) { global.tws_prog = 0; exit; } // up to 35 s (!confuse RNG is 10-30 s)
		if (_n > 0) tws_log("FAIL  OUTLIVED: " + string(_n) + " effect(s) still active 35 s later");
		tws_go("after");
		break;

	case "after":
		if (global.tws_t < 30) exit;
		var _ca   = global.tws_cases[global.tws_ci];
		var _leak = tws_leaks(global.tws_b);
		var _moved = (room != global.tws_b.room);
		if (_moved) _leak += " room-changed(now " + string(g.rm_name) + " hp=" + string(f.hp) + ")";
		// Nobody is holding the pad, so a verb that leaves Link at the same x but a different
		// height put him inside the floor or left him hanging: the chat chicken wore off 8 px
		// low and nothing here looked (found 2026-10-01 only because the NEXT verb, catslap,
		// could not move him).
		else if (instance_exists(global.pc) && abs(global.pc.x - global.tws_b.x) < 1 && abs(global.pc.y - global.tws_b.y) >= 2)
		{   _leak += " y-drift=" + string(global.pc.y - global.tws_b.y) + "(y " + string(global.tws_b.y) + " -> " + string(global.pc.y) + ")";  }
		if (_ca[0] == "challenge" && variable_global_exists("tw_challenge") && global.tw_challenge)
		{   // by design the challenge (flip + 4 hearts) lasts until the palace is left
			_leak = string_replace(_leak, " tw_flip", "");
			tws_log("   (challenge is ON and persistent by design -- cleared by the harness before the next verb)");
		}
		if (_ca[1] == "catslapcucco2" && variable_global_exists("tws_t2_save"))
		{   tws_log("   tier-2 active AT THE SLAP: " + string(global.tws_cs_t2));
			g.CuccoSpell2_Acquired = global.tws_t2_save[0]; g.CuccoSpell2_Option = global.tws_t2_save[1];  }
		if (_ca[1] == "catslapcucco" || _ca[1] == "catslapcucco2") tws_log("   catslap on a chicken: was chicken at the slap = " + string(variable_global_exists("tws_cs_cucco") ? global.tws_cs_cucco : "?")
		                                    + "  still chicken after the 3rd slap (frame 85) = " + string(variable_global_exists("tws_cs_cucco85") ? global.tws_cs_cucco85 : "?") + (variable_global_exists("tws_cs_cucco") && !global.tws_cs_cucco ? "  (NOT a chicken: CUCCO mode off on this save? result says nothing about the bug)" : ""));
		if ((_ca[1] == "catslap" || _ca[1] == "catslapcucco" || _ca[1] == "catslapcucco2") && string_pos("PASS", global.tws_row) == 1)
		{   // the slap must have MOVED Link (or fizzled with a reason off a battle screen) and cost no HP
			// peak, not net: the three slaps alternate sides, so the net move can be ~0 against a wall
			var _moved_px = max(abs(global.pc.x - global.tws_cs_x0), variable_global_exists("tws_cs_maxd") ? global.tws_cs_maxd : 0);
			var _fizz     = (string_pos("needs a battle screen", global.tws_row) > 0) || (string_pos("fizzled", global.tws_row) > 0);
			if (!_fizz && (_moved_px < 4 || f.hp < global.tws_cs_hp0))
			{   tws_log("FAIL  catslap: moved " + string(_moved_px) + " px, hp " + string(global.tws_cs_hp0) + " -> " + string(f.hp));  }
			else tws_log("   catslap: moved " + string(_moved_px) + " px, hp unchanged" + (_fizz ? " (fizzled by design here)" : ""));
			// what could hold him: lock bits, wall-contact bits (at the slap and now), the push he
			// was actually given (peak hspd byte), form, and who else is in the room
			if (!_fizz) tws_log("   catslap state: x " + string(global.tws_cs_x0) + " -> " + string(global.pc.x) + " y=" + string(global.pc.y)
			      + " cs " + string(global.tws_cs_cs0) + " -> " + string(global.pc.cs) + " peak_hspd=" + string(global.tws_cs_maxh)
			      + " pc_lock=" + string(g.pc_lock) + " cucco=" + string(pc_is_cucco())
			      + " enemies=" + string(instance_number(Enemy)) + " gui=" + string(g.gui_state) + " cutscene=" + string(g.cutscene));
		}
		if (variable_global_exists("tw_flash_timer") && global.tw_flash_timer > 0) _leak += " flash-still-on";
		if (_leak != "") tws_log("FAIL  LEAK after " + _ca[0] + ":" + _leak);
		if (string_pos("SHOT", _ca[2]) > 0) tws_shot(tw_slug(_ca[0]) + "_after");
		global.tws_ci++;
		if (_moved && global.tws_zone_label != "start")
		{   // bounced out of the zone (fall/exit) -- re-warp and carry on with the next verb
			tws_warp(tws_zones()[global.tws_zi][1]);
			tws_go("zone_wait");
			break;
		}
		tws_go("prep");
		break;

	case "death":
		// harness-forced death (no chat verb): arm a 60 s ice + chicken, die, and the new life
		// must start clean -- Lane 09-25: ice "stuck" after a death, chicken survived loads.
		if (global.tws_death_stage == 0)
		{   // run 3 ran this on the OVERWORLD, where is_dead does nothing: Link never died and
			// the check was meaningless. Go to a side-scroll room first.
			if (!tws_live()) exit;
			tw_effects_clear_all(false, false);
			global.tws_zone_label = "death";
			tws_warp("_WestA_0A");
			global.tws_death_stage = 10;
			tws_go("death");
			exit;
		}
		if (global.tws_death_stage == 10)
		{
			if (!tws_live() || g.room_type != "A") { global.tws_t = 0; exit; }
			if (global.tws_t < 120) exit;
			tws_log("---- death test in " + g.rm_name + " (type " + g.room_type + ")");
			tws_say("icefloor 60");
			tws_say("arise 60");
			global.tws_lives0 = global.pc_lives;
			tws_log("   armed: ice=" + string(global.tw_ice) + " cucco=" + string(pc_is_cucco())
			      + " active=" + string(array_length(global.tw_active)) + " lives=" + string(global.pc_lives));
			global.tws_death_stage = 1;
			global.tws_saw_death   = false;
			tws_go("death");
			g.dev_invState   = 0;
			g.DevTools_state = global.tws_devtools0;
			if (global.pc_lives < 2)
			{   // on a 1-life save the death landed on GAME OVER and the watchdog logged STUCK instead of a result
				global.pc_lives = 2;
				tws_log("   (harness topped lives up to 2 so the death lands on NEXT LIFE, not GAME OVER)");
			}
			adjust_stat(-9999, 0);
			global.pc.is_dead = true;
			exit;
		}
		if (global.tws_death_stage == 1)
		{   // the death must actually take us off the live screen (death room)
			if (room == rmB_Death || !instance_exists(global.pc)) global.tws_saw_death = true;
			if (!global.tws_saw_death && global.tws_t < 600) exit;
			if (!global.tws_saw_death)
			{
				tws_log("FAIL  [afterdeath]  Link never died (10 s) -- test invalid");
				tws_finish("death test invalid");
				exit;
			}
			global.tws_death_stage = 2;
			tws_go("death");
			exit;
		}
		if (global.tws_death_stage == 2)
		{   // respawned: settle, then check the new life
			if (!tws_live()) { global.tws_t = 0; exit; }
			if (global.tws_t < 90) exit;
			var _dl = tws_leaks({ lock : 0, cucco : false });
			var _clean = (_dl == "" && !global.tw_ice && !pc_is_cucco());
			tws_log((_clean ? "PASS" : "FAIL") + "  [afterdeath]  new life in " + g.rm_name + " starts clean   [lives "
			      + string(global.tws_lives0) + " -> " + string(global.pc_lives) + "  ice=" + string(global.tw_ice)
			      + " cucco=" + string(pc_is_cucco()) + " leaks:" + ((_dl == "") ? " none" : _dl) + "]");
			tws_shot("after_death");
			// death blame: the last hurt verb before the death was tstchatter's !icefloor, so the
			// kill is his ("KILLED BY ... / !ICEFLOOR  KILLS: 1" plate, !kills)
			var _kt = tw_kills_top(5);
			tws_log(((string_pos("tstchatter x1", _kt) > 0) ? "PASS" : "FAIL") + "  [afterdeath]  the death was credited to the chatter who armed the ice   [!kills -> " + ((_kt == "") ? "(nobody)" : _kt) + "]");
			global.tws_death_stage = 3;
			// zones left (the overworld) run after the death test; stage 3 puts the harness
			// invulnerability back on for them
			if (global.tws_zi < array_length(tws_zones())) tws_go("zone_start");
			else tws_finish("complete");
		}
		break;
	}
}

function tw_selftest_cases() {
	static _c = [
		// -- stat pokes / instant helpers ----------------------------------------
		["heal",       "toast", ""],
		["heal 5",     "toast", "quarter-boxes arg"],
		["hurt",       "toast", ""],
		["hurt 4",     "toast", ""],
		["mp",         "toast", ""],
		["drain",      "toast", ""],
		["1up",        "toast", ""],
		["invuln",     "toast", ""],
		["shake",      "toast", "SHOT screenshake placement"],
		// -- timed screen effects -------------------------------------------------
		["dark",       "toast", "SHOT may say no-dark-version -- still armed"],
		["flip",       "toast", "SHOT view while flipped"],
		["confuse",    "toast", "10-30s RNG"],
		["disco",      "toast", "SHOT"],
		["party",      "toast", "SHOT view during party"],
		["ice",        "toast", ""],
		["moon",       "toast", ""],
		["shrink",     "toast", "SHOT"],
		["grow 3",     "toast", "SHOT seconds arg"],
		["slow",       "toast", ""],
		["speed",      "toast", ""],
		["speed 5",    "toast", "seconds arg"],
		// -- music ----------------------------------------------------------------
		["music",      "toast", "random pick"],
		["music zzztop", "nomatch", "NEW no-match reason toast"],
		// -- spells ----------------------------------------------------------------
		["spell wibble", "toast", "SHOT = view AFTER flip/party/shrink/grow expired"],
		["spell",      "toast", "NEW which-one hint"],
		["fire",       "toast", "bare spell"],
		["thunder",    "toast", "bare spell"],
		["protect",    "toast", "bare spell"],
		["reflect",    "toast", "bare spell"],
		["jump",       "toast", "bare spell"],
		["life",       "toast", "bare spell"],
		["enigma",     "toast", "bare spell"],
		["summon",     "toast", "bare spell"],
		// -- hostile spawns -------------------------------------------------------
		["flame",      "toast", ""],
		["heckler",    "toast", "SHOT: name tag floats over the flame"],
		["taunt",      "toast", "12-19: a Shao Kahn line on demand"],
		["heylisten",  "toast", "12-19: a Navi line on demand"],
		["spawn",      "toast", "default daira"],
		["spawn goriya", "toast", ""],
		["spawn wibble", "toast", "unknown-enemy list toast"],
		["swarm",      "toast", ""],
		// -- crowd control --------------------------------------------------------
		["freeze",     "toast", "counts enemies"],
		["stun",       "toast", "freeze alias"],
		["smite",      "toast", ""],
		["clearscreen", "toast", "smite alias"],
		["curse",      "toast", ""],
		["poison",     "toast", ""],
		["root",       "toast", "7-12s RNG"],
		["deny",       "toast", "help listing"],
		["deny jump",  "toast", ""],
		["(deny chain)", "denyseq", "deny all -> undeny jump -> deny off -> undeny, same frame, real lock bits"],
		["stasis",     "toast", ""],
		["disorient",  "toast", ""],
		// -- help / forms / misc --------------------------------------------------
		["refill",     "toast", ""],
		["fairy",      "toast", "refill alias since 09-12"],
		["arise",      "toast", "chicken or link-again"],
		["chicken",    "toast", ""],
		["cucco",      "toast", ""],
		["link",       "toast", ""],
		["unchicken",  "toast", ""],
		["tax",        "toast", ""],
		["dmgup",      "toast", ""],
		["attrition",  "toast", ""],
		["meth",       "toast", "combo"],
		["quantumentangle", "toast", ""],
		["help",       "toast", "help card"],
		["challenge",  "toast", "needs-a-palace outside palaces"],
		["track",      "toast", "song alias (!song itself is gone: Streamlabs owns it)"],
		["np",         "toast", "song alias"],
		["fatality",   "toast", "MK2 splash on demand"],
		["version",    "toast", ""],
		["points",     "toast", "balance or off"],
		["ghost",      "toast", ""],
		["crush",      "toast", "needs-a-palace outside palaces"],
		["slimed 2 3", "toast", "10-24 suggest: slime rain, rank 2 for 3 s"],
		["rust",       "toast", "10-24 suggest: sword -2 levels"],
		["adhd 3",     "toast", "10-24 suggest: forced walk 3 s"],
		["spawn blue goriya 2", "toast", "10-24: colour versions"],
		["spawn random",        "toast", "10-24: random enemy from the whole table"],
		["haunt",      "toast", "Halloween combo: dark + ghost + skulls + 20 s of Castlevania"],
		["beef",       "toast", "Lane 10-28: double HP, double damage, 1.5x sprites"],
		["trickortreat", "toast", "Halloween gamble; refused with a toast outside Oct 24-31"],
		["reshuffle",  "toast", "ok or refused-with-reason"],
		["suggest test idea from selftest", "toast", "writes _tw_selftest_suggestions.txt (never the real inbox)"],
		// -- rocket league quick chat (plates OFF in the harness) -----------------
		["niceshot",   "toast", "rocket-league-is-off toast"],
		["gg",         "toast", ""],
		["thanks",     "toast", ""],
		// -- aliases (gate canonicalisation) --------------------------------------
		["tiny",       "toast", "alias -> shrink"],
		["statis",     "toast", "alias -> stasis"],
		["restore",    "toast", "alias -> refill"],
		["smith",      "toast", "alias -> smite"],
		// -- typos: NEAR miss -> NEW did-you-mean plate ----------------------------
		["stasus",     "mean",  "-> stasis"],
		["resuffle",   "mean",  "-> reshuffle"],
		["refil",      "mean",  "-> refill"],
		["smimte",     "mean",  "-> smite"],
		["ivuln",      "mean",  "-> invuln"],
		["chiken",     "mean",  "-> chicken"],
		// -- far-from-anything -> silence is CORRECT -------------------------------
		["zzz",        "silent", "no suggestion, no plate"],
		["papi",       "silent", ""],
		["butts",      "silent", ""],
		// -- (the death test is harness-driven, after the zones -- !kill was removed) --
		["refill",     "toast", "final"]
	];
	return _c;
}


/// one on/off key of UserPreferences.txt as save_game_pref wrote it: 1, 0, or -1 when the file does not have it
function tws_pref_flag(_key) {
	var _txt = tws_file_text(UserPrefFileName);
	if (_txt == "") return -1;
	var _dm = json_decode(_txt);
	if (!ds_map_is_live(_dm)) return -1;
	var _v = _dm[? _key];
	ds_map_destroy(_dm);
	if (is_undefined(_v) || is_string(_v)) return -1;
	return (_v > 0.5) ? 1 : 0;
}

/// "menus" mode, 12-26: the ROOM NAME row. The start value against the file (no line = hidden), two presses through the
/// real update function with the file read back, and a saved SHOW brought back by load_game_pref().
function tws_menus_room_name(_om) {
	var _v0 = (global.hud_room_name > 0.5), _f0 = tws_pref_flag("_RoomName_Show"), _v = [], _f = [], _ok = false;
	with (_om) _ok = OptionsMenu_option_is_avail(menu_state_OTHER, Other_ROOM_NAME) && val(dm_options[?"Other" + hex_str(Other_ROOM_NAME) + STR_Option + STR_Text], "") == "ROOM NAME";
	tws_feat("ROOM NAME row is there, and the name is hidden unless the file says SHOW", _ok && _v0 == (_f0 == 1), "setting " + string(_v0) + ", file " + string(_f0) + " (-1: not in the file)");
	repeat (2)
	{
		with (_om) { Other_cursor = Other_ROOM_NAME; timer = 0; timer2 = 0; a_button_pressed = true; Backout_requested = false; OptionsMenu_Other_update(); a_button_pressed = false; timer = 0; timer2 = 0; }
		array_push(_v, global.hud_room_name > 0.5); array_push(_f, tws_pref_flag("_RoomName_Show"));
	}
	tws_feat("ROOM NAME row: a press flips it and saves it, a second press puts it back", _v[0] != _v0 && _v[1] == _v0 && _f[0] == (_v[0] ? 1 : 0) && _f[1] == (_v[1] ? 1 : 0),
	         "setting " + string(_v0) + " -> " + string(_v[0]) + " -> " + string(_v[1]) + ", file " + string(_f[0]) + " -> " + string(_f[1]));
}

/// "menus" mode, 12-23: the SKULL REACTS row. Where it sits and what it says, what the game started with (the
/// line in UserPreferences.txt, or ON when the file has none yet), then one press and one more through the real
/// update function, the setting read back from the file after each. (RESET ALL SETTINGS is checked with the other
/// poked settings, the way back in through load_game_pref() by tws_menus_skull_reacts_load below;
/// selftest_hidden.py puts the player's own file back afterwards.)
function tws_menus_skull_reacts(_om) {
	var _place = false, _avail = false, _name = "", _s0 = "", _s1 = "", _help = "", _dchelp = "";
	with (_om)
	{
		_place = (Other_SKULL_REACTS == Other_DEATH_COUNTER + 1 && Other_MUSIC_ORDER == Other_SKULL_REACTS + 1 && Other_RESET == Other_MUSIC_ORDER + 1);
		_avail = OptionsMenu_option_is_avail(menu_state_OTHER, Other_SKULL_REACTS);
		var _dk = "Other" + hex_str(Other_SKULL_REACTS);
		_name   = string(val(dm_options[?_dk + STR_Option + STR_Text], ""));
		_s0     = string(val(dm_options[?_dk + STR_State + hex_str(0) + STR_Text], ""));
		_s1     = string(val(dm_options[?_dk + STR_State + hex_str(1) + STR_Text], ""));
		_help   = string(val(dm_options[?_dk + STR_Description + hex_str(0)], ""));
		_dchelp = string(val(dm_options[?"Other" + hex_str(Other_DEATH_COUNTER) + STR_Description + hex_str(0)], ""));
	}
	tws_feat("SKULL REACTS row: on the OTHER page right under DEATH COUNTER, OFF / ON, with its help line",
	         _place && _avail && _name == "SKULL REACTS" && _s0 == "OFF" && _s1 == "ON" && string_pos("BUBBLE", _help) > 0 && string_pos("GANON", _help) > 0,
	         "row '" + _name + "' " + _s0 + " / " + _s1 + (_place ? "" : "  NOT between DEATH COUNTER and MUSIC ORDER, RESET") + (_avail ? "" : "  NOT available") + "  help: " + _help);
	tws_feat("DEATH COUNTER help line no longer says D:N, NEXT TO LIVES", string_pos("D:N", _dchelp) == 0 && string_pos("NEXT TO LIVES", _dchelp) == 0 && string_pos("SKULL", _dchelp) > 0, _dchelp);

	var _v0 = (global.hud_skull_reacts > 0.5);
	// what the game started with. Unless the preferences were saved since the start (nothing in this mode has done
	// that yet), the file is still the one the game read then: no line for the setting (an older file) has to mean
	// ON, the default from g_Create
	var _f0 = tws_pref_flag("_DeathCounter_Reacts");
	tws_feat("SKULL REACTS: the game started with what UserPreferences.txt says, and with ON when the file has no line for it yet", _v0 == (_f0 != 0),
	         "the setting is " + (_v0 ? "ON" : "OFF") + ";  UserPreferences.txt " + ((_f0 < 0) ? "has no _DeathCounter_Reacts line: this run checked the default" : "says " + string(_f0)));
	with (_om) { Other_cursor = Other_SKULL_REACTS; timer = 0; timer2 = 0; a_button_pressed = true; Backout_requested = false; OptionsMenu_Other_update(); a_button_pressed = false; }
	var _v1 = (global.hud_skull_reacts > 0.5);
	var _f1 = tws_pref_flag("_DeathCounter_Reacts");
	with (_om) { Other_cursor = Other_SKULL_REACTS; timer = 0; timer2 = 0; a_button_pressed = true; Backout_requested = false; OptionsMenu_Other_update(); a_button_pressed = false; }
	var _v2 = (global.hud_skull_reacts > 0.5);
	var _f2 = tws_pref_flag("_DeathCounter_Reacts");
	with (_om) { timer = 0; timer2 = 0; }
	tws_feat("SKULL REACTS row: a press flips it and saves it, a second press puts it back",
	         _v1 != _v0 && _v2 == _v0 && _f1 == (_v1 ? 1 : 0) && _f2 == (_v2 ? 1 : 0),
	         "setting " + string(_v0) + " -> " + string(_v1) + " -> " + string(_v2) + ",  _DeathCounter_Reacts in UserPreferences.txt " + string(_f1) + " -> " + string(_f2) + "  (-1: not in the file)");
}

/// "menus" mode, 12-23: SKULL REACTS comes back from UserPreferences.txt the way it does when the game starts.
/// OFF is saved; the setting is put to ON in memory, which is what g_Create leaves before the file is read; then
/// load_game_pref() -- the real one, whole -- has to bring OFF back. Called after the last picture of the mode:
/// load_game_pref() also sets the window, the volumes and every other option again from the file (all as this
/// run saved them a moment ago). The setting and the file are put back as they were before the check.
function tws_menus_skull_reacts_load() {
	var _was = global.hud_skull_reacts;
	global.hud_skull_reacts = false;
	var _rn = global.hud_room_name; global.hud_room_name = true;
	save_game_pref();
	var _f = tws_pref_flag("_DeathCounter_Reacts");
	global.hud_skull_reacts = true; global.hud_room_name = false;
	load_game_pref();
	tws_feat("ROOM NAME: a saved SHOW comes back when the preferences are read", global.hud_room_name > 0.5, "setting " + string(global.hud_room_name));
	global.hud_room_name = _rn;
	var _l = (global.hud_skull_reacts > 0.5);
	global.hud_skull_reacts = _was;
	save_game_pref();
	tws_feat("SKULL REACTS: a saved OFF comes back through load_game_pref(), over the ON a game start begins with", _f == 0 && !_l,
	         "_DeathCounter_Reacts in UserPreferences.txt " + string(_f) + ",  the setting after load_game_pref() " + (_l ? "ON" : "OFF") + "  (-1: not in the file)");
}

/// Flag text "hud" (~55 s): the death counter's slot on the top bar (12-23 rework, ideas board D).
///   0-2    (0: did loading the save forget the number the bar showed last?) warp to a palace (key count on the
///          bar); arithmetic for every count 0..999, and who comes for which death; the counter at rest
///          at 0, 7, 68, 137 and 999, a picture each
///   3-5    a REAL death at 68: the bar comes back with 68, waits half a second, the Bubble stomps it to 69.
///          Pictures at the storyboard's frames; every drawn frame is held against the board's timetable
///   6-8    warp to a town (no keys): the arithmetic and the five pictures again
///   9      99 -> 100: Ganon, pictures at the storyboard's frames
///   10     7 -> 10 in one go (lives lost to a quick game over): Ganon, both places roll
///   11     the count goes up again while a reaction plays: that one is cut off, it starts over from the old
///          number and ends on the last one
///   12     the room is left while a reaction plays: it plays again in the next room
///   13-14  998 -> 1000: the bar stops at 999, and deaths past that move nothing
///   15     SKULL REACTS off: nothing moves at 68 -> 69 or at 99 -> 100, the eyes stay dark
///   16     the counter hidden while the count goes up: no late reaction when it is switched on
///   17     HUD STATE 1 has no death counter
/// Nothing presses a key and nothing here saves. The count, the lives and the settings it touches are put back
/// in memory before the game ends, so the save files and UserPreferences.txt stay as they were found.
/// Pictures: _tw_selftest_hud_<name>.png in the save folder.
/// WHAT A GREEN RUN PROVES: the PASS lines come from what HUD_Draw_deaths says it drew (Deaths_drawn_*) and from
/// arithmetic; nothing in here reads the screen. The look is checked on the 32 pictures, after the run, by
///   python -I _scripts/hud_tools/death_counter_shots_check.py
/// which draws each picture's slot again from the board's storyboard and compares pixels. It knows the pictures
/// by name: a picture added, renamed or taken at another frame here needs its row there (PICTURES, PLAYS).
function tws_hud_step() {

	global.tws_et++;
	var _h = noone;
	if (instance_exists(HUD)) _h = instance_find(HUD, 0);

	switch (global.tws_es)
	{
	case 0:
		if (!tws_live()) { global.tws_et = 0; break; }
		if (global.tws_et < 30) break;
		global.tws_zone_label = "hud";
		tws_log("---- hud: the death counter on the top bar (skull, number, SKULL REACTS)");
		if (file_exists(f.dl_file_names[|0]))
		{   // the autopilot loaded save 1 (file_load leaves early when the slot has no file: then nothing was loaded)
			tws_feat("loading a save forgets the number the bar showed last, so the loaded count goes on the bar without a reaction", global.tws_hud_load_reset,
			         (global.tws_hud_load_reset ? "a 0 left behind before the load had become -1 (not known) once save 1 was in"
			                                    : "a 0 left behind before the load was never seen as -1: file_load did not reset global.hud_deaths_shown"));
		}
		else tws_log("   (slot 1 has no save file: whether loading a save forgets the bar's last number was not checked)");
		global.tws_hud0 = {
			o_deaths : f.death_count,
			o_lives  : global.pc_lives,
			o_show   : global.dbg_death_counter_show,
			o_reacts : global.hud_skull_reacts,
			o_hud    : global.HUD_state,
			o_jokes  : (variable_global_exists("tw_death_jokes") && global.tw_death_jokes)
		};
		global.dbg_death_counter_show = true;
		global.hud_skull_reacts       = true;
		global.HUD_state              = 2;
		global.tw_death_jokes         = false; /* no gag plate in the pictures */
		global.tws_hud_place          = "palace";
		global.tws_hud_poked          = false;
		global.tws_hud_n0             = -1;
		global.tws_hud_rm             = "";
		if (!tws_warp("_PalcA_01")) { tws_log("FAIL  [hud]  no exit found for _PalcA_01"); tws_hud_end("hud: no palace"); exit; }
		tws_stage(1);
		break;

	case 1:
	case 7:
		// arrived: the palace has its key count on the bar, the town has not
		if (!tws_live() || _h == noone) { global.tws_et = 0; break; }
		if (global.tws_et < 120) break;
		tws_log("---- hud, " + global.tws_hud_place + ": " + string(g.rm_name) + "  dungeon_num=" + string(g.dungeon_num) + "  first line at y " + string(_h.Y_LINE1)
		      + "  life level at x " + string(_h.Level_LIF_xl - viewXL()) + "  skull at x " + string(_h.Deaths_xl - viewXL()) + "  game font " + string(global.game_font_idx));
		if (global.tws_es == 1) tws_feat("the palace room has the key count on the bar", g.dungeon_num > 0 && _h.Keys_can_draw, string(g.rm_name) + "  dungeon_num=" + string(g.dungeon_num));
		else                    tws_feat("the town room has no key count on the bar", !_h.Keys_can_draw, string(g.rm_name) + "  dungeon_num=" + string(g.dungeon_num));
		tws_hud_geometry(_h, global.tws_hud_place);
		tws_stage(global.tws_es + 1);
		break;

	case 2:
	case 8:
		// at rest: 0, 7, 68, 137, 999
		if (_h == noone) break;
		if (!tws_hud_rest(_h, global.tws_hud_place)) break;
		tws_stage(global.tws_es + 1);
		break;

	case 3:
		// a REAL death at 68: Link is killed, the death screen counts it, the next life starts
		if (global.tws_et == 1) { f.death_count = 68; global.hud_deaths_shown = -1; }
		if (global.tws_et < 10) break;
		tws_log("---- hud: a real death at 68, in " + string(g.rm_name));
		global.pc_lives        = max(global.pc_lives, 3); /* the death must land on NEXT LIFE, not GAME OVER */
		global.tws_death_stage = 1;                       /* harness invulnerability off */
		global.tws_saw_death   = false;
		tws_kill();
		tws_stage(4);
		break;

	case 4:
		// wait for the death screen: it has no bar, so the next bar that shows up is the one to watch
		if (room == rmB_Death || !instance_exists(global.pc)) global.tws_saw_death = true;
		if (global.tws_saw_death && _h == noone)
		{
			tws_hud_watch_start(1, 68, 69, [[8, "2_drops_in"], [12, "3_lands_number_hidden"], [20, "4_lifts_off_old_number_red"], [29, "5_digit_rolls"], [40, "6_new_number_red"]], "stomp");
			tws_stage(5);
			break;
		}
		if (global.tws_et < 900) break;
		tws_log("FAIL  [hud]  the real death: Link did not reach the death screen in 15 s");
		global.tws_death_stage = 0;
		tws_stage(6);
		break;

	case 5:
		// the bar comes back with the old number; half a second later the Bubble comes down
		if (tws_live()) global.tws_death_stage = 0; /* the new life: invulnerable again */
		tws_hud_watch();
		if (!global.tws_hud_w.w_done && global.tws_et < 1500) break;
		global.tws_death_stage = 0;
		tws_hud_grade("a real death at 68: once the bar is back the Bubble stomps the number and it rolls to 69", 1,
		              "f.death_count=" + string(f.death_count) + ", the new life is in " + string(g.rm_name));
		tws_stage(6);
		break;

	case 6:
		if (!tws_live()) { global.tws_et = 0; break; }
		if (global.tws_et < 30) break;
		global.tws_hud_place = "town";
		if (!tws_warp("_TownA_01")) { tws_log("FAIL  [hud]  no exit found for _TownA_01"); tws_hud_end("hud: no town"); exit; }
		tws_stage(7);
		break;

	case 9:
		// the big moment: 99 -> 100, Ganon instead of the Bubble
		if (global.tws_et == 1) { f.death_count = 99; global.hud_deaths_shown = -1; }
		if (global.tws_et < 8) break;
		if (global.tws_et == 8)
		{
			f.death_count = 100;
			tws_hud_watch_start(2, 99, 100, [[7, "2_comes_down"], [16, "3_ha"], [21, "4_mouth_shut"], [49, "5_back_up_99_red"], [60, "6_every_digit_rolls"]], "ganon");
		}
		tws_hud_watch();
		if (!global.tws_hud_w.w_done && global.tws_et < 600) break;
		tws_hud_grade("99 -> 100: Ganon comes down, laughs three times, and the number rolls to 100", 1, "in " + string(g.rm_name));
		tws_stage(10);
		break;

	case 10:
		// three deaths at once (lives lost to a quick game over), across 10: Ganon, and both places roll
		if (global.tws_et == 1) { f.death_count = 7; global.hud_deaths_shown = -1; }
		if (global.tws_et < 8) break;
		if (global.tws_et == 8) { f.death_count = 10; tws_hud_watch_start(2, 7, 10, [[60, "2_rolls_7_to_10"]], "jump"); }
		tws_hud_watch();
		if (!global.tws_hud_w.w_done && global.tws_et < 600) break;
		tws_hud_grade("7 -> 10 in one go: Ganon (it passes 10), the 7 rolls to 1, a 0 comes in, the eyes turn red", 1, "");
		tws_stage(11);
		break;

	case 11:
		// the count goes up again while a reaction plays (in play a death leaves the room first; the code path is the same)
		if (global.tws_et == 1) { f.death_count = 40; global.hud_deaths_shown = -1; global.tws_hud_poked = false; }
		if (global.tws_et < 8) break;
		if (global.tws_et == 8) { f.death_count = 41; tws_hud_watch_start(1, 40, 42, [], ""); }
		if (!global.tws_hud_poked && _h != noone && _h.Deaths_drawn_kind == 1 && _h.Deaths_drawn_t >= 20) { global.tws_hud_poked = true; f.death_count = 42; }
		tws_hud_watch();
		if (!global.tws_hud_w.w_done && global.tws_et < 900) break;
		tws_hud_grade("the count goes up again at frame 20 of a reaction (41, then 42): it starts over and ends on 42", 2, "");
		tws_stage(12);
		break;

	case 12:
		// the room is left while a reaction plays: the next room's bar plays it from the start
		if (global.tws_et == 1) { f.death_count = 30; global.hud_deaths_shown = -1; global.tws_hud_poked = false; global.tws_hud_rm = string(g.rm_name); }
		if (global.tws_et < 8) break;
		if (global.tws_et == 8) { f.death_count = 31; tws_hud_watch_start(1, 30, 31, [], ""); }
		if (!global.tws_hud_poked && _h != noone && _h.Deaths_drawn_kind == 1 && _h.Deaths_drawn_t >= 8)
		{
			global.tws_hud_poked = true;
			if (!tws_warp("_PalcA_01")) tws_log("FAIL  [hud]  leaving the room mid-reaction: no exit found for _PalcA_01");
		}
		tws_hud_watch();
		if (!global.tws_hud_w.w_done && global.tws_et < 1500) break;
		tws_hud_grade("the room is left at frame 8 of a reaction: it plays again from the start in the next room and ends on 31", 2,
		              global.tws_hud_rm + " -> " + string(g.rm_name));
		tws_stage(13);
		break;

	case 13:
		// past 999 the bar stops: 998 -> 1000 is the Bubble to 999 (it sits centred on three digits)
		if (!tws_live() && global.tws_et < 8) { global.tws_et = 0; break; }
		if (global.tws_et == 1) { f.death_count = 998; global.hud_deaths_shown = -1; }
		if (global.tws_et < 8) break;
		if (global.tws_et == 8) { f.death_count = 1000; tws_hud_watch_start(1, 998, 999, [[12, "2_bubble_on_three_digits"]], "cap"); }
		tws_hud_watch();
		if (!global.tws_hud_w.w_done && global.tws_et < 600) break;
		tws_hud_grade("998 -> 1000: the bar stops at 999 (the Bubble; no hundred is passed)", 1, "f.death_count=" + string(f.death_count));
		tws_stage(14);
		break;

	case 14:
		if (global.tws_et == 1) { f.death_count = 1001; tws_hud_watch_start(0, 999, 999, [], ""); }
		tws_hud_watch();
		if (global.tws_et < 80) break;
		tws_hud_quiet("a death past 999 (1000 -> 1001): nothing moves, the bar stays at 999", "999", true);
		tws_stage(15);
		break;

	case 15:
		// SKULL REACTS off: a death and a big moment, and nothing on the bar may move
		if (global.tws_et == 1) { global.hud_skull_reacts = false; f.death_count = 68; global.hud_deaths_shown = -1; }
		if (global.tws_et == 8) { f.death_count = 69; tws_hud_watch_start(0, 69, 69, [], ""); }
		if (global.tws_et >= 8 && global.tws_et < 130) tws_hud_watch();
		if (global.tws_et == 130)
		{
			tws_hud_quiet("SKULL REACTS off, 68 -> 69: nothing moves, a white 69 at once, dark eyes", "69", false);
			f.death_count = 99;
		}
		if (global.tws_et == 138) { f.death_count = 100; tws_hud_watch_start(0, 100, 100, [], ""); }
		if (global.tws_et >= 138 && global.tws_et < 260) tws_hud_watch();
		if (global.tws_et < 260) break;
		tws_shot("off_100_plain_skull");
		tws_hud_quiet("SKULL REACTS off, 99 -> 100: no Ganon, a white 100 at once, dark eyes even at 100", "100", false);
		global.hud_skull_reacts = true;
		tws_stage(16);
		break;

	case 16:
		// the counter hidden while the count goes up: switching it on later must not play that death
		if (global.tws_et == 1)  { f.death_count = 5; global.hud_deaths_shown = -1; }
		if (global.tws_et == 8)  { global.dbg_death_counter_show = false; }
		if (global.tws_et == 14) { global.tws_hud_n0 = -1; if (_h != noone) global.tws_hud_n0 = _h.Deaths_drawn_n; f.death_count = 6; }
		if (global.tws_et == 50)
		{
			tws_feat("DEATH COUNTER on HIDE: the slot is not drawn", _h != noone && _h.Deaths_drawn_n == global.tws_hud_n0,
			         "drawn " + string(global.tws_hud_n0) + " times before, " + ((_h != noone) ? string(_h.Deaths_drawn_n) : "?") + " after 36 frames");
			global.dbg_death_counter_show = true;
			tws_hud_watch_start(0, 6, 6, [], "");
		}
		if (global.tws_et >= 50 && global.tws_et < 170) tws_hud_watch();
		if (global.tws_et < 170) break;
		tws_hud_quiet("the counter was hidden while the count went 5 -> 6: switched on, it shows 6 and nothing moves", "6", false);
		tws_stage(17);
		break;

	case 17:
		// HUD STATE 1 (only what the original game shows) has no death counter
		if (global.tws_et == 1) global.HUD_state = 1;
		if (global.tws_et == 8) { global.tws_hud_n0 = -1; if (_h != noone) global.tws_hud_n0 = _h.Deaths_drawn_n; }
		if (global.tws_et < 40) break;
		tws_shot("hud_state_1_no_counter");
		tws_feat("HUD STATE 1 (original info only): the death counter is not drawn", _h != noone && _h.Deaths_drawn_n == global.tws_hud_n0,
		         "drawn " + string(global.tws_hud_n0) + " times before, " + ((_h != noone) ? string(_h.Deaths_drawn_n) : "?") + " after 32 frames");
		tws_hud_end("hud only");
		exit;

	default:
		tws_hud_end("hud: unknown stage " + string(global.tws_es));
		exit;
	}
}

/// "hud" mode: put back what the test changed (in memory -- it never saved anything) and end the game
function tws_hud_end(_why) {
	if (variable_global_exists("tws_hud0"))
	{
		var _b = global.tws_hud0;
		if (instance_exists(f)) f.death_count = _b.o_deaths;
		global.pc_lives               = _b.o_lives;
		global.dbg_death_counter_show = _b.o_show;
		global.hud_skull_reacts       = _b.o_reacts;
		global.HUD_state              = _b.o_hud;
		global.tw_death_jokes         = _b.o_jokes;
		global.hud_deaths_shown       = -1;
	}
	global.tws_death_stage = 0;
	tws_finish(_why);
}

/// "hud" mode: arithmetic on the places HUD_Step and HUD_Draw use. No picture needed for these.
function tws_hud_geometry(_h, _place) {
	// the neighbours on the bar's first line, as HUD_Draw places them
	var _left  = _h.Level_LIF_xl + 16;                                /* first pixel after the life level's digit cell */
	var _right = viewXR() - string_length(string(g.rm_name)) * 8 - 2; /* first pixel of the room name (right-aligned, 2 px inset) */
	var _slot_l = 9999, _slot_r = 9999, _in_l = 9999, _in_r = 9999;
	for (var _n = 0; _n <= 999; _n++)
	{
		var _len = string_length(string(HUD_deaths_num(_n)));
		_slot_l = min(_slot_l, _h.Deaths_xl - _left);
		_slot_r = min(_slot_r, _right - (_h.Deaths_xl + 8 + (_len << 3)));
		if (_n > 0)
		{   // whoever comes for the death that makes it _n: Ganon's head is columns 3-20 of his 24, the Bubble fills its 16
			var _big = HUD_deaths_is_big(_n - 1, _n);
			var _gx  = HUD_deaths_guest_x(_big ? 2 : 1, _h.Deaths_xl + 8, _n - 1, _n);
			_in_l = min(_in_l, (_gx + (_big ? 3 : 0)) - _h.Deaths_xl);
			_in_r = min(_in_r, (_h.Deaths_xl + 32) - (_gx + (_big ? 21 : 16)));
		}
	}
	tws_feat("arithmetic, " + _place + ": at every count 0..999 the counter keeps clear of the life level and the room name", _slot_l >= 1 && _slot_r >= 1,
	         "skull at x " + string(_h.Deaths_xl - viewXL()) + ", " + string(_slot_l) + " px after the life level; with three digits " + string(_slot_r) + " px before the room name " + string(g.rm_name));
	tws_feat("arithmetic, " + _place + ": for every death 1..999 the visitor stays inside the counter's own 32 px", _in_l >= 0 && _in_r >= 0,
	         "least room on the left " + string(_in_l) + " px, on the right " + string(_in_r) + " px");
	if (_place != "palace") return;

	// once is enough for the rest. Rows: the tables are for a first line at y 4
	var _low_b = -99, _low_g = -99;
	for (var _t = 0; _t < array_length(_h.Deaths_BUBBLE_Y); _t++)
	{   if (_h.Deaths_BUBBLE_Y[_t] > -16) _low_b = max(_low_b, _h.Deaths_BUBBLE_Y[_t] + 15);  }
	for (var _t = 0; _t < array_length(_h.Deaths_GANON_Y); _t++)
	{
		var _ha = (_t >= 16 && _t < 46 && ((_t - 16) mod 10) < 5);
		_low_g = max(_low_g, _h.Deaths_GANON_Y[_t] + (_ha ? 23 : 22));
	}
	tws_feat("arithmetic: the Bubble never gets below row 17 and Ganon never below row 19 of the bar's 21", _low_b <= 17 && _low_g <= 19 && _h.Y_LINE1 == 4,
	         "the Bubble's lowest ink row " + string(_low_b) + ", Ganon's " + string(_low_g) + ", first line at y " + string(_h.Y_LINE1));
	var _tt = (array_length(_h.Deaths_BUBBLE_Y) == 28 && array_length(_h.Deaths_GANON_Y) == 58 && array_length(_h.Deaths_ROLL_PX) == 12 && _h.Deaths_LEAD == 30
	        && _h.Deaths_T_HIT[0] == 11 && _h.Deaths_T_BACK[0] == 16 && _h.Deaths_T_ROLL[0] == 23 && _h.Deaths_T_NEW[0] == 35 && _h.Deaths_T_COOL[0] == 75
	        && _h.Deaths_T_HIT[1] == 11 && _h.Deaths_T_BACK[1] == 46 && _h.Deaths_T_ROLL[1] == 54 && _h.Deaths_T_NEW[1] == 66 && _h.Deaths_T_COOL[1] == 106);
	tws_feat("the timetable is the board's: half a second of the old number, then 1.27 s (the Bubble) or 1.78 s (Ganon)", _tt,
	         "the Bubble " + string(_h.Deaths_T_COOL[0] + 1) + " frames, Ganon " + string(_h.Deaths_T_COOL[1] + 1) + " frames, wait " + string(_h.Deaths_LEAD));

	// who comes: Ganon for the death that makes it 10, 50 or a full hundred, and for a count that jumps past one of
	// those; the Bubble for every other death. (The reactions played further down only pass 10 and 100.)
	var _bigs = "";
	for (var _n = 1; _n <= 999; _n++)
	{   if (HUD_deaths_is_big(_n - 1, _n)) _bigs += string(_n) + " ";  }
	var _jumps = (HUD_deaths_is_big(8, 11) && HUD_deaths_is_big(48, 52) && HUD_deaths_is_big(195, 203) && HUD_deaths_is_big(0, 999)
	          && !HUD_deaths_is_big(0, 9) && !HUD_deaths_is_big(10, 49) && !HUD_deaths_is_big(50, 99) && !HUD_deaths_is_big(100, 199));
	tws_feat("arithmetic: Ganon comes for the death that makes it 10, 50, 100, 200 ... 900 and for a count that jumps past one of those, the Bubble for every other",
	         _bigs == "10 50 100 200 300 400 500 600 700 800 900 " && _jumps,
	         "Ganon at " + _bigs + (_jumps ? "; jumps 8>11, 48>52, 195>203, 0>999 are his, 0>9, 10>49, 50>99, 100>199 are not" : "; A COUNT THAT JUMPS IS JUDGED WRONGLY"));

	// the pictures: sizes as built by _scripts/hud_tools/death_counter_sprites.py, and a row of plain red digits per game font
	var _spr = (sprite_get_width(spr_Deaths_icon) == 8 && sprite_get_height(spr_Deaths_icon) == 8
	         && sprite_get_width(spr_Deaths_icon_red) == 8 && sprite_get_height(spr_Deaths_icon_red) == 8
	         && sprite_get_width(spr_Deaths_bubble) == 16 && sprite_get_height(spr_Deaths_bubble) == 16
	         && sprite_get_xoffset(spr_Deaths_bubble) == 0 && sprite_get_yoffset(spr_Deaths_bubble) == 0
	         && sprite_get_width(spr_Deaths_ganon1) == 24 && sprite_get_height(spr_Deaths_ganon1) == 26
	         && sprite_get_xoffset(spr_Deaths_ganon1) == 0 && sprite_get_yoffset(spr_Deaths_ganon1) == 0
	         && sprite_get_width(spr_Deaths_ganon2) == 24 && sprite_get_height(spr_Deaths_ganon2) == 26
	         && sprite_get_xoffset(spr_Deaths_ganon2) == 0 && sprite_get_yoffset(spr_Deaths_ganon2) == 0
	         && sprite_get_width(spr_Deaths_digits) == 80 && sprite_get_height(spr_Deaths_digits) == (array_length(_h.Deaths_FLAT_FONTS) << 3));
	var _fonts = (ds_list_size(global.dl_game_font) == array_length(_h.Deaths_FLAT_FONTS));
	for (var _fi = 0; _fonts && _fi < array_length(_h.Deaths_FLAT_FONTS); _fi++)
	{   _fonts = (global.dl_game_font[|_fi] == _h.Deaths_FLAT_FONTS[_fi] && sprite_get_width(_h.Deaths_FLAT_FONTS[_fi]) == 8);  }
	tws_feat("the six new pictures are in the game at their sizes, and the plain red digits have a row for every game font", _spr && _fonts,
	         "digits sheet " + string(sprite_get_width(spr_Deaths_digits)) + "x" + string(sprite_get_height(spr_Deaths_digits)) + ", game fonts " + string(ds_list_size(global.dl_game_font))
	         + (_spr ? "" : "  A PICTURE HAS THE WRONG SIZE OR ORIGIN") + (_fonts ? "" : "  THE FONT LIST DOES NOT MATCH THE SHEET'S ROWS"));
}

/// "hud" mode: the counter at rest at 0, 7, 68, 137 and 999 -- one picture each, 8 frames apart.
/// Returns true when all five are done. Each count is put on the bar the way a loaded save is (no reaction).
function tws_hud_rest(_h, _place) {
	var _counts = [0, 7, 68, 137, 999];
	var _i = (global.tws_et - 1) div 8;
	var _p = (global.tws_et - 1) mod 8;
	if (_i >= array_length(_counts))
	{
		tws_feat("the counter at rest in the " + _place + ": 0, 7, 68, 137, 999 (white number, eyes red from 10 on)", global.tws_hud_ok, global.tws_hud_d);
		return true;
	}
	if (_i == 0 && _p == 0) { global.tws_hud_ok = true; global.tws_hud_d = ""; }
	if (_p == 0) { f.death_count = _counts[_i]; global.hud_deaths_shown = -1; }
	if (_p == 6)
	{
		var _good = (_h.Deaths_drawn_text == string(_counts[_i]) && _h.Deaths_drawn_mode == 0 && _h.Deaths_drawn_guest == 0 && _h.Deaths_drawn_kind == 0
		          && _h.Deaths_drawn_eyes == (_counts[_i] >= 10));
		global.tws_hud_ok = global.tws_hud_ok && _good;
		global.tws_hud_d += string(_counts[_i]) + ": '" + string(_h.Deaths_drawn_text) + "' " + (_h.Deaths_drawn_eyes ? "red" : "dark") + " eyes" + (_good ? "" : " WRONG") + "   ";
		tws_shot(_place + "_rest_" + string(_counts[_i]));
	}
	return false;
}

/// "hud" mode: start watching the death counter. kind 1 = the Bubble is due, 2 = Ganon, 0 = nothing may move.
/// num0 -> num1: the numbers. shots: [frame of the reaction, picture name] pairs in order ("" as name: no pictures).
function tws_hud_watch_start(_kind, _num0, _num1, _shots, _name) {
	global.tws_hud_w = {
		w_kind : _kind, w_num0 : _num0, w_num1 : _num1, w_shots : _shots, w_name : _name,
		w_seen_id : noone, w_seen_n : -1,
		w_frames : 0, w_lead : 0, w_starts : 0, w_last_t : -1, w_t_max : -1, w_cut : -1, w_gaps : 0, w_missed : 0, w_wrong : 0, w_bad : 0, w_first_bad : "",
		w_moved : 0, w_red : 0, w_at_new : -1, w_si : 0, w_late : 0, w_done : false, w_text : "", w_eyes : false
	};
}

/// "hud" mode: one frame of watching. Reads what HUD_Draw_deaths last put on screen (Deaths_drawn_*), holds every
/// reaction frame against the board's timetable (its own copy of the numbers), and takes the pictures that are due.
function tws_hud_watch() {
	var _w = global.tws_hud_w;
	if (_w.w_done || !instance_exists(HUD)) return;
	var _h = instance_find(HUD, 0);
	if (_h.id == _w.w_seen_id && _h.Deaths_drawn_n == _w.w_seen_n) return; /* the slot was not drawn since the last look */
	if (_h.id == _w.w_seen_id && _h.Deaths_drawn_n > _w.w_seen_n + 1) _w.w_missed += _h.Deaths_drawn_n - _w.w_seen_n - 1;
	if (_h.id != _w.w_seen_id && _w.w_starts == 0) _w.w_lead = 0;          /* a new bar: its half second starts with it */
	_w.w_seen_id = _h.id;
	_w.w_seen_n  = _h.Deaths_drawn_n;
	if (_h.Deaths_drawn_n <= 0) return;                                    /* a new bar that has not been drawn yet */
	_w.w_frames++;
	_w.w_text = _h.Deaths_drawn_text;
	_w.w_eyes = _h.Deaths_drawn_eyes;
	if (_w.w_at_new < 0 && _w.w_text == string(_w.w_num1)) _w.w_at_new = _w.w_frames;
	var _k = _h.Deaths_drawn_kind;
	var _t = _h.Deaths_drawn_t;
	if (_k != 0 || _h.Deaths_drawn_mode != 0 || _h.Deaths_drawn_guest != 0) _w.w_moved++;
	if (_h.Deaths_drawn_eyes) _w.w_red++;

	if (_k == 0)
	{   // at rest
		_w.w_last_t = -1;
		if (_h.Deaths_drawn_mode != 0 || _h.Deaths_drawn_guest != 0)
		{
			_w.w_bad++;
			if (_w.w_first_bad == "") _w.w_first_bad = "at rest, yet number mode " + string(_h.Deaths_drawn_mode) + " and visitor " + string(_h.Deaths_drawn_guest);
		}
		if (_w.w_starts == 0)
		{   // the old number stands
			_w.w_lead++;
			if (_w.w_kind != 0 && (_w.w_text != string(_w.w_num0) || _w.w_eyes != (_w.w_num0 >= 10)))
			{
				_w.w_bad++;
				if (_w.w_first_bad == "") _w.w_first_bad = "before the visitor the bar showed '" + _w.w_text + "' with " + (_w.w_eyes ? "red" : "dark") + " eyes, not the old number";
			}
			if (_w.w_lead == 10 && _w.w_name != "") tws_shot(_w.w_name + "_1_before");
		}
		else if (global.hud_deaths_shown == _w.w_num1)
		{   // the reaction is over and the new number has settled
			_w.w_done = true;
			if (_w.w_name != "") tws_shot(_w.w_name + "_7_calm_again");
		}
		return;
	}

	// a frame of a reaction
	if (_k != _w.w_kind) _w.w_wrong++;
	if (_t == 0)
	{   // a start. The second one: note the frame the first try got to
		if (_w.w_starts == 1) _w.w_cut = _w.w_t_max;
		_w.w_starts++;
	}
	if (_w.w_last_t >= 0 && _t != _w.w_last_t + 1) _w.w_gaps++;
	_w.w_last_t = _t;
	_w.w_t_max  = max(_w.w_t_max, _t);

	// what the board draws in this frame:  [0] the Bubble   [1] Ganon
	var _ki = (_k == 2) ? 1 : 0;
	var _HIT = [11, 11], _BACK = [16, 46], _ROLL = [23, 54], _NEW = [35, 66];
	var _RPX = [1, 1, 2, 2, 3, 4, 4, 5, 5, 6, 6, 7];
	var _xm = 2, _xr = 7, _xg = 0;
	if (_t < _HIT[_ki])       { _xm = 0; _xr = 0; }
	else if (_t < _BACK[_ki]) { _xm = 1; _xr = 0; }
	else if (_t < _ROLL[_ki]) { _xr = 0; }
	else if (_t < _NEW[_ki])  { _xr = _RPX[_t - _ROLL[_ki]]; }
	if (_ki == 0) { if (_t >= 2 && _t <= 24) _xg = 1; }
	else if (_t <= 57) { _xg = (_t >= 16 && _t < 46 && ((_t - 16) mod 10) < 5) ? 3 : 2; }
	var _xe = (((_t < _HIT[_ki]) ? _w.w_num0 : _w.w_num1) >= 10);
	if (_h.Deaths_drawn_mode != _xm || _h.Deaths_drawn_roll != _xr || _h.Deaths_drawn_guest != _xg || _h.Deaths_drawn_eyes != _xe)
	{
		_w.w_bad++;
		if (_w.w_first_bad == "")
		{
			_w.w_first_bad = "frame " + string(_t) + " drew number mode " + string(_h.Deaths_drawn_mode) + " roll " + string(_h.Deaths_drawn_roll) + " visitor " + string(_h.Deaths_drawn_guest)
			               + " red eyes " + string(_h.Deaths_drawn_eyes) + ", the board has " + string(_xm) + " / " + string(_xr) + " / " + string(_xg) + " / " + string(_xe);
		}
	}
	if (_t < _HIT[_ki] && _h.Deaths_drawn_text != string(_w.w_num0))
	{   // the visitor is on its way down: the old number stands, also when the reaction starts over
		_w.w_bad++;
		if (_w.w_first_bad == "") _w.w_first_bad = "frame " + string(_t) + " showed '" + string(_h.Deaths_drawn_text) + "' under the visitor on its way down, not the old number " + string(_w.w_num0);
	}

	// the storyboard's pictures
	if (_w.w_name != "" && _w.w_si < array_length(_w.w_shots) && _t >= _w.w_shots[_w.w_si][0])
	{
		if (_t != _w.w_shots[_w.w_si][0]) _w.w_late++;
		tws_shot(_w.w_name + "_" + _w.w_shots[_w.w_si][1] + "_t" + string(_t));
		_w.w_si++;
	}
}

/// "hud" mode: PASS or not for a watched reaction. starts: how often it has to start (2 = it was cut off once).
/// A reaction that starts once must come after 29-32 drawn frames of the old number (30 by the code; a count that
/// was poked in by this test is seen a frame or two before the bar's own step sees it).
/// One that starts twice must really have been cut off: its first try ended before the frame the new number
/// stands from. (A reaction left to play to its end, with a second one after it, starts twice as well.)
function tws_hud_grade(_title, _starts, _extra) {
	var _w = global.tws_hud_w;
	var _last = (_w.w_kind == 2) ? 105 : 74; /* the last frame of a reaction; the one after is calm */
	var _new_at = (_w.w_kind == 2) ? 66 : 35; /* from this frame on the new number stands */
	var _ok = _w.w_done && _w.w_starts == _starts && _w.w_wrong == 0 && _w.w_bad == 0 && _w.w_gaps == 0 && _w.w_t_max == _last
	       && _w.w_late == 0 && (_w.w_name == "" || _w.w_si == array_length(_w.w_shots))
	       && _w.w_text == string(_w.w_num1) && _w.w_eyes == (_w.w_num1 >= 10) && global.hud_deaths_shown == _w.w_num1;
	if (_starts == 1) _ok = _ok && _w.w_lead >= 29 && _w.w_lead <= 32;
	if (_starts == 2) _ok = _ok && _w.w_cut >= 0 && _w.w_cut < _new_at;
	tws_feat(_title, _ok,
	         ((_w.w_kind == 2) ? "Ganon" : "the Bubble") + ": " + string(_w.w_lead) + " frames of the old number first, started " + string(_w.w_starts) + "x, frames 0.." + string(_w.w_t_max)
	         + ((_w.w_starts < 2) ? "" : " (the first try got to frame " + string(_w.w_cut) + ((_w.w_cut < _new_at) ? ": cut off)" : ": NOT CUT OFF, it played on to the new number)"))
	         + ", " + string(_w.w_bad) + " frame(s) off the board's timetable" + ((_w.w_first_bad == "") ? "" : " (first: " + _w.w_first_bad + ")")
	         + ", " + string(_w.w_gaps) + " skipped, " + string(_w.w_wrong) + " with the wrong visitor, pictures " + string(_w.w_si) + "/" + string(array_length(_w.w_shots))
	         + ((_w.w_late == 0) ? "" : " (" + string(_w.w_late) + " late)") + ((_w.w_missed == 0) ? "" : ", " + string(_w.w_missed) + " drawn frame(s) not looked at")
	         + "; ends on '" + _w.w_text + "' with " + (_w.w_eyes ? "red" : "dark") + " eyes"
	         + (_w.w_done ? "" : "  NOT FINISHED") + ((_extra == "") ? "" : "   " + _extra));
}

/// "hud" mode: PASS or not for a quiet watch -- nothing moved, the bar shows the given text (from the third
/// drawn frame at the latest), and the eyes were red in every frame or in none
function tws_hud_quiet(_title, _text, _red) {
	var _w = global.tws_hud_w;
	var _ok = _w.w_frames >= 30 && _w.w_moved == 0 && _w.w_text == _text && _w.w_at_new >= 1 && _w.w_at_new <= 3 && _w.w_red == (_red ? _w.w_frames : 0);
	tws_feat(_title, _ok,
	         "watched " + string(_w.w_frames) + " frames: " + string(_w.w_moved) + " with something moving, red eyes in " + string(_w.w_red) + "; the bar shows '" + _w.w_text
	         + "' (from frame " + string(_w.w_at_new) + ")");
}

/// "feat" mode, 12-24: where a present lands. Walls and pits are put into the room's own solid grid around Link,
/// one case after the other, and taken out again before anything else runs.
function tws_present_spots() {
	var _pc = global.pc, _face = (_pc.xScale < 0) ? -1 : 1, _keep = ds_grid_create(global.dg_solid_w, global.dg_solid_h);
	ds_grid_copy(_keep, global.dg_solid);
	var _w = global.dg_solid_w - 1, _h = global.dg_solid_h - 1, _say = "";
	var _free = tw_present_spot();
	tws_feat("PRESENT: in the open it lands 40 px in front of Link, over his head, as before", is_array(_free) && _free[0] == _pc.xl + 40 * _face && _free[1] == _pc.yt - 24, string(_free));
	// a wall from top to bottom, 24 px ahead of his middle
	var _c = clamp((_pc.x + 24 * _face) >> 3, 0, _w);
	ds_grid_set_region(global.dg_solid, _c, 0, _c, _h, TID_SOLID1);
	var _a = tw_present_spot(), _aok = false;
	if (is_array(_a)) { var _wx = _c * 8; _aok = (_face > 0) ? (_a[0] + 16 <= _wx) : (_a[0] >= _wx + 8); }
	tws_feat("PRESENT: a wall in front of Link: it lands on his side of it", _aok, string(_a) + " wall x=" + string(_c * 8) + " link x=" + string(_pc.x));
	ds_grid_copy(global.dg_solid, _keep);
	// no floor anywhere ahead of him
	var _p0 = (_face > 0) ? clamp((_pc.x + 12) >> 3, 0, _w) : 0, _p1 = (_face > 0) ? _w : clamp((_pc.x - 12) >> 3, 0, _w);
	ds_grid_set_region(global.dg_solid, _p0, 0, _p1, _h, 0);
	var _b = tw_present_spot(), _bok = is_array(_b) && ((_face > 0) ? (_b[0] + 8 < _p0 * 8) : (_b[0] + 8 >= (_p1 + 1) * 8));
	tws_feat("PRESENT: a pit in front of Link: it lands where there is a floor", _bok, string(_b) + " pit columns " + string(_p0) + ".." + string(_p1));
	ds_grid_copy(global.dg_solid, _keep);
	// no floor at all: refused, nothing made
	ds_grid_clear(global.dg_solid, 0);
	var _n0 = instance_number(all), _r = tw_present_drop("tst", ""), _n1 = instance_number(all);
	tws_feat("PRESENT: no floor anywhere: refused, no box", string_pos("no room", _r) > 0 && _n0 == _n1, _r);
	ds_grid_copy(global.dg_solid, _keep);
	ds_grid_destroy(_keep);
}

/// "menus" mode, 12-24: the three rows near the top of the TWITCH page, and what HELPERS ONLY lets through
function tws_helpers_only(_om) {
	var _rows = [
		[Twitch.INFLIVES, "INFINITE LIVES", "inf_lives", function() { return global.tw_inf_lives; }],
		[Twitch.XMAS,     "XMAS MODE",      "xmas",      function() { return global.tw_xmas_on; }],
		[Twitch.HELPONLY, "HELPERS ONLY",   "help_only", function() { return global.tw_help_only; }]
	];
	for (var _i = 0; _i < array_length(_rows); _i++)
	{
		var _r = _rows[_i], _get = _r[3], _v = [_get(), 0, 0], _f = ["", "", ""];
		for (var _n = 1; _n <= 2; _n++)
		{
			with (_om) { menu_state = menu_state_TWITCH; Twitch_cursor = _r[0]; timer = 0; timer2 = 0; a_button_pressed = true; Backout_requested = false; OptionsMenu_Twitch_update(); a_button_pressed = false; }
			_v[_n] = _get(); _f[_n] = tws_cfg_read(_r[2]);
		}
		tws_feat("TWITCH page, " + _r[1] + ": A flips it, the file follows, A again puts it back",
		         _om.Twitch_dg[#_r[0], 0] == _r[1] && _v[1] != _v[0] && _v[2] == _v[0] && _f[1] == (_v[1] ? "1" : "0") && _f[2] == (_v[2] ? "1" : "0"),
		         string(_v[0]) + " -> " + string(_v[1]) + " (file " + _f[1] + ") -> " + string(_v[2]) + " (file " + _f[2] + ")");
	}
	var _bad = "", _nasty = ["hurt","drain","poison","curse","attrition","tax","dmgup","steal","rob","thief","pickpocket","catslap","rust","adhd","beef","slow","shrink","grow",
		"flip","confuse","disorient","party","disco","shake","dark","ice","icefloor","moon","root","stasis","deny","ghost","flashbang","spawn","slimed","swarm","ambush","boulder",
		"flute","prison","flame","heckler","crush","arise","chicken","cucco","cuco","reshuffle","challenge","meth","quantumentangle","trickortreat","haunt","vote","gorilla"];
	for (var _k = 0; _k < array_length(_nasty); _k++) if (tw_verb_is_friendly(_nasty[_k])) _bad += " " + _nasty[_k];
	var _all = tw_verb_all(), _left = "";
	for (var _k = 0; _k < array_length(_all); _k++)
	{   // every verb of the game must have been sorted, one way or the other
		var _in = (_all[_k] == "spell") || tw_verb_is_friendly(_all[_k]);
		for (var _q = 0; _q < array_length(_nasty) && !_in; _q++) if (_nasty[_q] == _all[_k]) _in = true;
		if (!_in) _left += " " + _all[_k];
	}
	tws_feat("HELPERS ONLY: no nasty verb on the friendly list, and every verb of the game is sorted", _bad == "" && _left == "", "wrong:" + _bad + "  not sorted:" + _left);
	tws_feat("HELPERS ONLY: !spell fire is fine, !spell fairy (chicken) is not", tw_verb_is_friendly("spell", "fire") && !tw_verb_is_friendly("spell", "fairy"), "");
	var _h0 = global.tw_help_only, _e0 = global.tw_enabled, _p0 = global.tw_points_on;
	global.tw_enabled = true; global.tw_points_on = false; global.tw_help_only = true;
	twitch_apply("hurt", "", "tstmenu", 0); var _t1 = global.tw_toast, _k1 = global.tw_apply_ok;
	twitch_apply("blackout", "", "tstmenu", 0); var _t2 = global.tw_toast;
	twitch_apply("version", "", "tstmenu", 0); var _t3 = global.tw_toast;
	global.tw_help_only = _h0; global.tw_enabled = _e0; global.tw_points_on = _p0;
	tws_feat("HELPERS ONLY: !hurt and !blackout (= dark) are refused and not charged, !version answers",
	         string_pos("HELPERS ONLY", _t1) > 0 && !_k1 && string_pos("HELPERS ONLY", _t2) > 0 && string_pos(zalia_build_day(), _t3) > 0, _t1 + " | " + _t2 + " | " + _t3);
}


/// Flag text "yard" (~40 s): the game over screen at nine death counts, a picture each (_tw_selftest_yard_*.png), and
/// one death watched while its crosses rise. The count, the XP and the settings are put back in memory; nothing saves.
/// The pictures are compared with the approved mock-up by _scripts/hud_tools/graveyard_shots_check.py.
function tws_yard_step() {
	static _case = [[3,-1], [68,65], [69,66], [99,96], [100,98], [137,134], [250,247], [999,996], [1234,1231]]; // deaths, count at the last screen
	if (global.tws_es == 0)
	{
		if (!tws_live() || ++global.tws_et < 30) exit;
		global.tws_zone_label = "yard";
		global.tws_y0 = { n : f.death_count, xp : f.xp, on : global.go_yard, r : global.go_yard_rise, x : global.tw_xmas_force, j : global.tw_death_jokes, h : global.tw_last_hurter };
		global.go_yard = true; global.tw_xmas_force = 0; global.tw_death_jokes = true; global.tw_last_hurter = "";
		tws_yard_rules();
		global.tws_es = -1; global.tws_et = 0;
		// a real one first: the last life lost in play, through the death screen, to Ganon
		f.death_count = 67; global.go_yard_rise = false; global.go_last = -1;
		global.tws_y0.lives = global.pc_lives; global.pc_lives = 1; global.tws_death_stage = 1;
		tws_kill();
		exit;
	}
	if (global.tws_es == -1)
	{
		global.tws_et++;
		if (instance_exists(GameOverScreen))
		{
			var _gr = instance_find(GameOverScreen, 0);
			if ($F2 - _gr.timer < 40) exit;
			tws_shot("real");
			tws_feat("YARD: the last life lost in play ends on the graveyard, that death counted", _gr.YARD_on && _gr.YARD_n == 68 && _gr.YARD_new == 3, "deaths=" + string(_gr.YARD_n) + " line: " + _gr.TEXT_LINE2);
		}
		else if (global.tws_et < 1500) exit;
		else tws_log("FAIL  [yard]  the real death never reached GAME OVER");
		global.pc_lives = global.tws_y0.lives; global.tws_death_stage = 0;
		global.tws_es = 1; global.tws_et = 0;
	}
	var _i = global.tws_es - 1;
	if (_i == array_length(_case) + 1)
	{   // the title screen: version and build day in the corner
		if (++global.tws_et == 1) room_goto_(rmB_Title);
		if (global.tws_et < 150) exit;
		tws_feat("the title screen is up for its picture", instance_exists(TitleScreen), zalia_build_day());
		tws_shot("title"); global.tws_es++; exit;
	}
	if (_i <= array_length(_case))
	{   // one more round after the pictures: 68 deaths with the motion on
		var _rise = (_i == array_length(_case)), _c = _rise ? _case[1] : _case[_i];
		global.tws_et++;
		if (instance_exists(global.pc)) global.pc.visible = false; // the test jumps here with a living Link; after a real game over he is not there
		if (global.tws_et == 1)
		{
			f.death_count = _c[0]; global.go_yard_rise = _rise;
			global.go_last = (_c[1] < 0) ? -1 : { save : f.file_num, n : _c[1], t : current_time - 600000 };
			room_goto_(rmB_GameOver);
		}
		var _seen = instance_exists(GameOverScreen), _t = _seen ? $F2 - instance_find(GameOverScreen, 0).timer : -1;
		if (!_seen && global.tws_et > 200) { tws_log("FAIL  [yard]  the game over screen did not come up at " + string(_c[0])); global.tws_es++; global.tws_et = 0; }
		if (_seen && global.tws_et > 5)
		{
			if (_rise)
			{
				if (_t == 12 || _t == 30 || _t == 50) tws_shot("rise_" + string(_t));
				if (_t >= 70) { tws_shot("rise_70"); global.tws_es++; global.tws_et = 0; }
			}
			else if (_t >= 40)
			{
				var _go = instance_find(GameOverScreen, 0);
				tws_shot(string(_c[0]));
				tws_feat("YARD at " + string(_c[0]) + ": right count, right number of new ones, a line that fits", _go.YARD_n == _c[0] && _go.YARD_new == 3 - (_c[0] == 100) && go_line_cells(_go.TEXT_LINE2, _c[0]) <= 33,
				         "new=" + string(_go.YARD_new) + " line: " + _go.TEXT_LINE2);
				global.tws_es++; global.tws_et = 0;
			}
		}
		exit;
	}
	var _b = global.tws_y0;
	f.death_count = _b.n; f.xp = _b.xp; global.go_yard = _b.on; global.go_yard_rise = _b.r; global.tw_xmas_force = _b.x; global.tw_death_jokes = _b.j; global.tw_last_hurter = _b.h; global.go_last = -1;
	tws_finish("yard only");
}

/// "yard" mode: arithmetic and the lines, no picture needed
function tws_yard_rules() {
	var _bad = "", _n;
	for (_n = 0; _n <= 999; _n++) if (array_length(go_yard_cells(_n div 100)) < _n mod 100) _bad += " " + string(_n);
	tws_feat("YARD: room for every cross from 0 to 999, 100 places left at 900", _bad == "" && array_length(go_yard_cells(9)) == 100 && array_length(go_yard_cells(0)) == 120, "too few at:" + _bad);
	var _r0 = global.go_yard_rise; global.go_yard_rise = true;
	var _ok = go_yard_rise(0, 0, 3) == 0 && go_yard_rise(24, 0, 3) == 12 && go_yard_rise(36, 2, 3) == 0 && go_yard_rise(60, 2, 3) == 12 && go_yard_rise(60, 39, 40) == 12;
	global.go_yard_rise = false; _ok = _ok && go_yard_rise(0, 2, 3) == 12; global.go_yard_rise = _r0;
	tws_feat("YARD: new crosses stand after a second, at once with GRAVES RISE off", _ok, "");
	_bad = "";
	var _x0 = global.tw_xmas_force; global.tw_xmas_force = 1;
	for (_n = 1; _n <= 1200; _n++) repeat (6)
	{
		global.go_last = (irandom(1) == 0) ? -1 : { save : f.file_num, n : max(0, _n - 3), t : current_time - choose(5000, 900000) };
		global.tw_last_hurter = choose("", "", "abcdefghijklmnopqrstuvwxy"); global.tw_last_hurter_t = current_time;
		var _l = go_line_pick(_n, go_yard_last(_n));
		if (go_line_cells(_l, _n) > 33 || string_pos("{A}", _l) > 0) _bad += " " + string(_n) + ":" + _l;
	}
	global.tw_last_hurter = "";
	tws_feat("GANON'S LINES: 7200 draws from 1 to 1200 deaths all fit, with a 25 letter chatter too", _bad == "", string_copy(_bad, 1, 200));
	global.go_last = -1; var _l69 = go_line_pick(69, 66);
	tws_feat("GANON'S LINES: passing 100 is always the statue, 69 its own two, and a hundred skipped over still counts",
	         go_line_pick(101, 98) == "{N}. I BUILT YOU A STATUE." && (_l69 == "{N}. NICE." || _l69 == "{N}. NO. I WILL NOT SAY IT.") && go_line_pick(202, 199) == "{N}. HAVE ANOTHER.", "");
	global.tw_xmas_force = _x0; global.go_recent = [];
}

/// @description  tws_joke_lines() -- 2026-12-25: the joke picks. Every line must be in the sprite font and fit its place.
function tws_joke_lines() {
	var _bad = "", _seen = {};
	repeat (1500)
	{
		var _l = tw_death_plate_line();
		_seen[$ _l] = true;
		if (string_length(_l) > 52 || tw_font_clean(_l, "") != _l || string_pos("{", _l) > 0) _bad = _l;
	}
	tws_feat("death plate: lines fit two rows and the font, many different ones", _bad == "" && variable_struct_names_count(_seen) > 35, string(variable_struct_names_count(_seen)) + " lines seen, bad='" + _bad + "'");

	var _dc = f.death_count, _ex = 0, _ot = "";
	var _nums = [1, 50, 69, 100, 420];
	for (var _i = 0; _i < 5; _i++) { f.death_count = _nums[_i]; if (string_pos("DEATH " + string(_nums[_i]) + ".", tw_death_exact_line()) == 1) _ex++; }
	f.death_count = 70; _ot = tw_death_exact_line();
	f.death_count = _dc;
	tws_feat("death plate: 1, 50, 69, 100 and 420 have their own line, 70 has none", _ex == 5 && _ot == "", string(_ex) + " of 5, 70='" + _ot + "'");

	var _verbs = tw_verb_all(), _q = 0; _bad = "";
	for (var _i = 0; _i < array_length(_verbs); _i++) repeat (12)
	{
		var _t = tw_verb_quip(_verbs[_i]);
		if (_t == "") continue;
		_q++;
		if (string_length(_t) > 26 || tw_font_clean(_t, "") != string_upper(_t)) _bad = _t;
	}
	tws_feat("command quips fit one row and the font", _q > 200 && _bad == "", string(_q) + " picks, bad='" + _bad + "'");

	var _new = ["mybad","sorry","omg","holycow","sick","needboost","igotit","taketheshot","thisisrl"], _n = 0;
	for (var _i = 0; _i < array_length(_new); _i++)
		if (array_contains(_verbs, _new[_i]) && tw_points_cost(_new[_i], "") == 0 && tw_verb_is_friendly(_new[_i]) && tw_help_line(_new[_i]) != "") _n++;
	tws_feat("new quick chat words: known, free, allowed in HELPERS ONLY, on the help card", _n == 9, string(_n) + " of 9");

	var _rl0 = global.tw_rl, _ts0 = global.tw_toasts, _mu0 = global.tw_rl_mute_until; _n = 0; _bad = "";
	global.tw_rl = true; global.tw_rl_mute_until = 0;
	for (var _i = 0; _i < array_length(_new); _i++)
	{
		global.tw_toasts = [];
		twitch_apply(_new[_i], "", "tstrl", "");
		if (array_length(global.tw_toasts) == 1 && global.tw_toasts[0].title != "THANKS!" && global.tw_toasts[0].sub == "FROM TSTRL") _n++; else _bad = _new[_i];
	}
	global.tw_rl = _rl0; global.tw_toasts = _ts0; global.tw_rl_mute_until = _mu0; global.tw_toast_timer = 0;
	tws_feat("new quick chat words draw their own plate", _n == 9, string(_n) + " of 9, bad='" + _bad + "'");

	var _cats = ["", "help", "hurt", "chaos", "mobs", "fun", "rl", "mods"]; _bad = "";
	for (var _c = 0; _c < array_length(_cats); _c++)
	{
		var _rows = tw_help_rows(_cats[_c]);
		for (var _i = 0; _i < array_length(_rows); _i++) if (string_length(_rows[_i]) > 40 || tw_font_clean(_rows[_i], "") != _rows[_i]) _bad = _rows[_i];
	}
	tws_feat("help card: every row is 40 letters or less and in the font", _bad == "", "bad='" + _bad + "'");

	var _jm = global.tw_jokes_mode, _hf = 0, _hm = 0, _hn = 0; _bad = "";
	global.tw_jokes_mode = 1;
	repeat (120) { tw_help_show("chaos"); if (global.tw_help_foot != "") { _hf++; if (string_length(global.tw_help_foot) > 40 || tw_font_clean(global.tw_help_foot, "") != global.tw_help_foot) _bad = global.tw_help_foot; } }
	repeat (40)  { tw_help_show("mobs"); if (global.tw_help_foot != "") _hm++; tw_help_show(""); if (global.tw_help_foot != "") _hm++; }
	global.tw_jokes_mode = 0;
	repeat (40)  { tw_help_show("chaos"); if (global.tw_help_foot != "") _hn++; }
	global.tw_jokes_mode = _jm; global.tw_help_timer = 0; global.tw_help_foot = ""; global.tw_help_cat = "";
	tws_feat("help card joke row: now and then, never on the tall pages or with CHAT JOKES on NORMAL", _hf > 15 && _hf < 80 && _hm == 0 && _hn == 0 && _bad == "", string(_hf) + " of 120, tall=" + string(_hm) + " normal=" + string(_hn) + " bad='" + _bad + "'");

	tws_feat("number tails: (NICE) on 69, only when there is room", tw_number_tail(69) == "  (NICE)" && tw_number_tail(70) == "" && tw_number_tail(9001) == "  (OVER 9000)"
		&& tw_toast_tail_fits("tst -> 1UP", "  (NICE)") && !tw_toast_tail_fits("tst -> ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTU", "  (NICE)"), "ok");

	var _tl = tw_title_line();
	tws_feat("title screen: seasonal line", string_length(_tl) >= 4 && string_length(_tl) <= 17, "'" + _tl + "'");

	var _vs0 = global.tw_vs_screen, _sp0 = global.tw_splash_enabled, _lf = {}; _bad = "";
	global.tw_vs_screen = true; global.tw_splash_enabled = true;
	repeat (600) { tw_vs_start(); _lf[$ global.tw_vs_left] = true; if (string_length(global.tw_vs_left) > 5 || string_length(global.tw_vs_name) > 11) _bad = global.tw_vs_left + "/" + global.tw_vs_name; }
	global.tw_vs_screen = _vs0; global.tw_splash_enabled = _sp0; global.tw_vs_timer = 0; global.tw_vs_left = "LINK";
	tws_feat("VS banner joke names", _bad == "" && variable_struct_exists(_lf, "LINK") && variable_struct_exists(_lf, "LANE") && variable_struct_exists(_lf, "ERROR"), string(variable_struct_get_names(_lf)) + " bad='" + _bad + "'");

	var _keys = ["02_50_A", "02_51_A", "02_53_A", "02_54_A", "02_55_A", "02_56_A", "02_57_A", "04_50_B", "04_52_B"]; _n = 0;
	for (var _i = 0; _i < 9; _i++) if (!is_undefined(g.DIALOGUE_WINDOW.dm_dialogue[? _keys[_i] + "_ALT"])) _n++;
	tws_feat("Halloween town text: nine second lines and one for Error", _n == 9 && !is_undefined(g.DIALOGUE_WINDOW.dm_dialogue[? "09_52_A"]), string(_n) + " of 9");
}


/// "life" mode, 12-25: room graves, nemesis, run card, chat mood and the popup queue, with a picture of each.
/// Everything is put into the save in memory only; the last step is a real death.
function tws_life_step() {
	var _t = ++global.tws_et, _s = global.tws_es;
	if (_s != 9 && !tws_live()) { if (_t > 1500) { tws_log("FAIL  [life]  no live screen in step " + string(_s)); tws_finish("life"); } exit; }
	switch (_s)
	{
	case 0: // popups
		if (_t == 1)
		{
			global.tws_zone_label = "life";
			var _k = ds_map_keys_to_array(f.dm_quests), _j;
			for (_j = 0; _j < array_length(_k); _j++) if (string_pos("TWR_", string(_k[_j])) == 1) ds_map_delete(f.dm_quests, _k[_j]);
			global.tw_mood_mode = 2; global.tw_toast_max = 2; global.tw_graves = true; global.tw_nemesis_on = true; global.tw_help_only = false;
			global.tw_vs_mode = false; global.tw_challenge = false;
			global.tw_toasts = []; global.tws_vis = 0;
			for (_j = 0; _j < 3; _j++) tw_toast_push("HEAL", "FROM " + ["ANNA", "BOB", "CHARLIE"][_j], "warn", "egg");
			tw_toast_push("SHRINK", "FROM ANNA", "warn", "egg"); tw_toast_push("FLIP", "FROM BOB", "warn", "egg"); tw_toast_push("DARK", "FROM ZED", "warn", "egg");
			var _q = global.tw_toasts;
			tws_feat("POPUPS: three times the same is one plate with X3 and all three names", array_length(_q) == 4 && _q[0].num == 3 && _q[0].sub == "FROM ANNA, BOB, CHARLIE", string(array_length(_q)) + " plates, " + _q[0].sub);
		}
		var _v = 0; for (var _i = 0; _i < array_length(global.tw_toasts); _i++) if (global.tw_toasts[_i].age > 0) _v++;
		global.tws_vis = max(global.tws_vis, _v);
		if (_t == 45) tws_shot("popups");
		if (_t == 130) tws_feat("POPUPS: the waiting ones get their turn", tws_plate("HEAL") == "" && tws_plate("FLIP") != "", string(array_length(global.tw_toasts)) + " left");
		if (_t == 480)
		{
			tws_feat("POPUPS: never more than two on screen, all gone at the end", global.tws_vis == 2 && array_length(global.tw_toasts) == 0, "most at once " + string(global.tws_vis) + ", left " + string(array_length(global.tw_toasts)));
			tws_stage(1);
		}
		break;
	case 1: // graves
		if (_t == 1)
		{
			repeat (3) tw_grave_add();
			var _g = tw_grave_get(g.rm_name);
			tws_feat("ROOM GRAVES: three deaths here, one cross on the floor under Link", is_array(_g) && _g[2] == 3 && abs(_g[1] - global.pc.yb) <= 8, string(_g) + " feet at " + string(global.pc.yb));
			global.tws_px = global.pc.x; set_xy(global.pc, global.pc.x + 28, global.pc.y);
		}
		if (_t == 40)
		{
			tws_shot("grave");
			tws_feat("ROOM GRAVES: the cross stands in the room", instance_exists(obj_tw_grave) && obj_tw_grave.deaths == 3, "");
			global.tw_graves = false;
		}
		if (_t == 45) { tws_feat("ROOM GRAVES off: it is gone", !instance_exists(obj_tw_grave), ""); global.tw_graves = true; tws_stage(2); }
		break;
	case 2: // nemesis
		if (_t == 1)
		{
			with (Enemy) instance_destroy();
			for (var _d = 1; _d <= 3; _d++)
			{
				global.tw_hit_by = "moblin"; global.tw_hit_t = current_time; tw_nemesis_death();
				if (_d == 2) tws_feat("NEMESIS: two deaths are not enough", tw_run_get("NEMESIS", "") == "", "");
			}
			tws_feat("NEMESIS: the third death to a moblin names him", tw_run_get("NEMESIS", "") == "moblin" && tws_plate("NEMESIS: ") != "", tws_plate("NEMESIS: "));
			var _sp = tw_present_spot(); if (is_undefined(_sp)) _sp = [global.pc.xl + 40, global.pc.yt];
			global.tws_mob = GameObject_create(_sp[0], _sp[1], MoblA, 1); global.tws_hp = global.tws_mob.hp;
			global.tws_two = GameObject_create(_sp[0], _sp[1], MoblA, 1);
		}
		if (_t == 60)
		{
			tws_shot("nemesis");
			var _n = 0; with (MoblA) if (tw_nemesis_is(id)) _n++;
			var _m = global.tw_nem_id;
			tws_feat("NEMESIS: one moblin is him, with half as much health again", _n == 1 && _m != noone && _m.hp == global.tws_hp + ceil(global.tws_hp * 0.5), "tagged " + string(_n) + ", hp " + string(global.tws_hp) + " -> " + ((_m != noone) ? string(_m.hp) : "-"));
			// the same hit from him and from an ordinary moblin
			var _o = (_m == global.tws_mob) ? global.tws_two : global.tws_mob, _hit = [0, 0], _who = [_o, _m];
			if (_m != noone && instance_exists(_o))
			{
				var _dt = g.DevTools_state, _hp0 = f.hp; g.DevTools_state = false;
				for (var _h = 0; _h < 2; _h++) { f.hp = get_stat_max(STR_Heart); var _a = f.hp; global.pc.iframes_timer = 0; PC_take_damage(_who[_h]); _hit[_h] = _a - f.hp; }
				g.DevTools_state = _dt; f.hp = _hp0; global.pc.is_dead = false; f.xpDrain = 0;
			}
			tws_feat("NEMESIS: he hits half as hard again, and the game knows who it was", _hit[0] > 0 && _hit[1] == ceil(_hit[0] * 1.5) && global.tw_hit_by == "moblin", "damage " + string(_hit[0]) + " and " + string(_hit[1]) + ", by " + global.tw_hit_by);
			// a shot counts for whoever threw it
			var _ax = instance_exists(_o) ? GOC1_create(_o.xl, _o.yt, 1, _o.projectile, _o.projectile_ver) : noone;
			tw_hit_note(_ax); tws_feat("NEMESIS: a thrown spear counts for the moblin", global.tw_hit_by == "moblin", global.tw_hit_by);
			if (_ax && instance_exists(_ax)) instance_destroy(_ax);
			global.tw_toasts = [];
			if (_m != noone) damage_gob(_m, 9999, 1);
		}
		if (_t == 100)
		{
			tws_shot("nemesis_down");
			tws_feat("NEMESIS: beaten pays XP and he is forgotten", tw_run_get("NEMESIS", "") == "" && tw_run_get("NEMDOWN") == 1 && global.tw_nem_id == noone, string(tw_run_get("NEM_moblin")) + " deaths left on him");
			with (Enemy) instance_destroy();
			tws_stage(3);
		}
		break;
	case 3: // mood
		if (_t == 1)
		{
			global.tw_toasts = []; global.tw_mood = 0; global.tw_mood_said = {};
			tw_mood_words("ann", "gg nice!"); tw_mood_words("ann", "gg"); tw_mood_words("bob", "boo, die"); tw_mood_words("cy", "gg"); tw_mood_words("dan", "what is this game");
			tws_feat("CHAT MOOD: words count once per chatter", global.tw_mood == 5, string(global.tw_mood));
			global.tw_mood = 0; tw_mood_verb("ann", true); tw_mood_verb("bob", false); tw_mood_verb("bob", false);
			tws_feat("CHAT MOOD: commands count more", global.tw_mood == -14 && tw_run_get("HELP_ann") == 1, string(global.tw_mood));
			global.tw_mood = 90; var _n0 = instance_number(Item);
			var _ok = tw_mood_act();
			tws_feat("CHAT MOOD: a nice chat drops something", _ok && global.tw_mood == 45, "items " + string(_n0) + " -> " + string(instance_number(Item)) + "  " + tws_plate("CHAT"));
			global.tw_mood = 90;
		}
		if (_t == 40) tws_shot("mood_nice");
		if (_t == 41)
		{
			with (Item) instance_destroy(); global.tw_toasts = [];
			var _e0 = instance_number(Enemy); global.tw_mood = -90;
			var _ok2 = tw_mood_act();
			tws_feat("CHAT MOOD: a mean chat sends one enemy", _ok2 && instance_number(Enemy) == _e0 + 1 && global.tw_mood == -45, tws_plate("CHAT"));
			global.tw_help_only = true; global.tw_mood = -90;
			tws_feat("CHAT MOOD: nobody is sent with HELPERS ONLY on", !tw_mood_act(), ""); global.tw_help_only = false;
		}
		if (_t == 80) { tws_shot("mood_mean"); with (Enemy) instance_destroy(); global.tw_mood = 0; global.tw_toasts = []; tws_stage(4); }
		break;
	case 4: // run card, every row, the longest names
		if (_t == 1)
		{
			global.tws_dc = f.death_count; f.death_count = 137;
			tw_run_set("MOBS", 1482); tw_run_set("BY_ironknuckle", 21); tw_run_set("CMDS", 903); tw_run_set("HELP_abcdefghijklmnopqrstuvwxy", 88); tw_run_set("KILL_bob", 31);
			var _cn = ["abcdefghijklmnopqrstuvwxy", "anna", "bob", "charlie", "dave", "eve"], _cv = ["quantumentangle", "heal", "hurt", "music", "arise", "gg"];
			for (var _w = 0; _w < 6; _w++) { tw_run_set("C_" + _cn[_w], 9000 - _w * 700); tw_run_set("V_" + _cn[_w] + "|" + _cv[_w], 4000 - _w * 600); tw_run_set("V_" + _cn[_w] + "|dark", 7); }
			tw_run_set("U_quantumentangle", 9999);
			var _c0 = tw_run_get("C_anna"), _u0 = tw_run_get("U_shake"), _k0 = tw_run_get("CMDS"); tws_line("Anna", "!shake");
			tws_feat("CHAT CARD: a command that lands is counted for its chatter, whatever the capitals", tw_run_get("C_anna") == _c0 + 1 && tw_run_get("V_anna|shake") == 1 && tw_run_get("U_shake") == _u0 + 1 && tw_run_get("CMDS") == _k0 + 1, "");
			tw_run_card_build();
			var _r = global.tw_card.rows, _wide = string_length(global.tw_card.foot), _cc = global.tw_card.chat;
			for (var _c = 0; _c < array_length(_r); _c++) _wide = max(_wide, string_length(_r[_c][0]) + string_length(_r[_c][1]) + 1);
			for (_c = 0; _c < array_length(_cc.all); _c++) _wide = max(_wide, string_length(_cc.all[_c][0]) + string_length(_cc.all[_c][1]) + 1);
			for (_c = 0; _c < array_length(_cc.top); _c++) _wide = max(_wide, string_length(_cc.top[_c].joke), string_length(_cc.top[_c].who) + string_length(_cc.top[_c].verb) + string_length(string(_cc.top[_c].vn)) + 4);
			tws_feat("RUN CARDS: six rows for the player, five chatters, three for all, all of it fits", array_length(_r) == 6 && array_length(_cc.top) == 5 && array_length(_cc.all) == 3 && _wide <= TW_CARD_W, string(array_length(_r)) + "/" + string(array_length(_cc.top)) + "/" + string(array_length(_cc.all)) + ", widest " + string(_wide));
			tws_feat("CHAT CARD: busiest first, each with the command they used most", _cc.top[1].who == "ANNA" && _cc.top[1].verb == "HEAL" && _cc.top[2].verb == "HURT", "");
			// every joke for every command the game knows: fits the card, the font can draw it, no repeats on one card
			var _bad = "", _all = array_concat(tw_selftest_cases(), tws_zone_cases()), _seen = 0;
			for (_c = 0; _c <= array_length(_all); _c++)
			{
				var _verb = (_c == array_length(_all)) ? "" : string_split(_all[_c][0], " ")[0], _pl = tw_smack_pool(_verb);
				for (var _jj = 0; _jj < array_length(_pl); _jj++) { _seen++; if (string_length(_pl[_jj]) > TW_CARD_W || tw_toast_clean(_pl[_jj]) != _pl[_jj]) _bad += " " + _pl[_jj]; }
			}
			repeat (300)
			{
				var _us = []; for (_c = 0; _c < 5; _c++) { var _jk = tw_smack(choose("hurt", "hurt", "heal", ""), choose(2, 90), choose(3, 100, 120), _c, _us); if (string_length(_jk) > TW_CARD_W || tw_toast_clean(_jk) != _jk) _bad += " " + _jk; }
				for (_c = 0; _c < 5; _c++) for (_jj = _c + 1; _jj < 5; _jj++) if (_us[_c] == _us[_jj]) _bad += " twice:" + _us[_c];
			}
			for (_c = 0; _c < 130; _c += 7) { f.death_count = _c; repeat (8) { var _ft = tw_run_card_foot(); if (string_length(_ft) > TW_CARD_W || tw_toast_clean(_ft) != _ft) _bad += " " + _ft; } }
			f.death_count = 137;
			tws_feat("CHAT CARD: every joke fits, can be drawn and comes once a card", _bad == "", string(_seen) + " looked at." + string_copy(_bad, 1, 200));
			global.tw_card_show = 1; global.tw_toasts = [];
		}
		if (_t == 10) { tws_shot("runcard"); global.tw_card_show = 2; }
		if (_t == 20) { tws_shot("chatcard"); global.tw_card_show = 0; f.death_count = global.tws_dc; tw_effects_clear_all(false, false); tws_stage(8); }
		break;
	case 8: // a real death
		if (_t < 30) exit;
		global.tws_rm = g.rm_name; global.tws_gn = tw_grave_get(g.rm_name)[2];
		global.pc_lives = 3; global.tws_death_stage = 1; global.tw_hit_by = "goriya"; global.tw_hit_t = current_time;
		tws_stage(9); tws_kill();
		break;
	case 9:
		if (_t > 1500) { tws_log("FAIL  [life]  no new life after the death"); tws_finish("life"); exit; }
		if (_t < 60 || !tws_live()) exit;
		global.tws_death_stage = 0;
		if (++global.tws_vis < 62) exit; // a second into the new life
		if (g.rm_name == global.tws_rm) tws_feat("A REAL DEATH: the cross stands there in the new life", instance_exists(obj_tw_grave) && obj_tw_grave.deaths == global.tws_gn + 1, "");
		tws_feat("A REAL DEATH: the cross there counts one more, the enemy too", tw_grave_get(global.tws_rm)[2] == global.tws_gn + 1 && tw_run_get("NEM_goriya") == 1, "graves " + string(tw_grave_get(global.tws_rm)) + ", goriya " + string(tw_run_get("NEM_goriya")));
		tws_shot("new_life");
		tws_finish("life");
		break;
	}
}

/// "ending" mode, 12-25: Link walks into Zelda's room with the game won. Toad card, run card, then the credits room.
function tws_ending_step() {
	var _t = ++global.tws_et;
	if (_t == 1)
	{
		global.tws_zone_label = "ending"; global.tws_part = -1; global.tws_card = 0;
		f.quest_num = 1; f.death_count = 68;
		tw_run_set("MOBS", 612); tw_run_set("BY_goriya", 14); tw_run_set("CMDS", 903); tw_run_set("HELP_anna", 88); tw_run_set("KILL_bob", 31);
		var _cn = ["bob", "anna", "sleepymoblin", "charlie", "zed"], _cv = ["hurt", "heal", "arise", "music", "swarm"], _ct = [212, 131, 97, 54, 33];
		for (var _w = 0; _w < 5; _w++) { tw_run_set("C_" + _cn[_w], _ct[_w]); tw_run_set("V_" + _cn[_w] + "|" + _cv[_w], round(_ct[_w] * 0.6)); }
		tw_run_set("U_hurt", 240); global.tws_card2 = 0;
		g.game_end_state = 1; tws_warp("_WestA_00");
	}
	global.tws_prog = 0;
	if (_t > 5700) { tws_log("FAIL  [ending]  not through after 95 s, part " + string(global.tws_part) + " cutscene " + string(g.cutscene)); tws_finish("ending"); exit; }
	if (instance_exists(Cutscene_GameEnd_1A))
	{
		var _c = instance_find(Cutscene_GameEnd_1A, 0);
		if (g.cutscene_part > global.tws_part) { global.tws_part = g.cutscene_part; tws_log("   part " + string(global.tws_part) + " at frame " + string(_t)); }
		if (g.cutscene_part == 7 && variable_instance_exists(_c, "run_card_timer"))
		{
			if (_c.toad_card_timer == 300) tws_shot("toad");
			if (_c.run_card_timer == 1150) tws_shot("runcard");
			if (_c.toad_card_timer <= 0 && _c.run_card_timer > 0) global.tws_card++;
			if (_c.run_card_timer <= 0 && _c.chat_card_timer == 1400) tws_shot("chatcard");
			if (_c.run_card_timer <= 0 && _c.chat_card_timer > 0) global.tws_card2++;
		}
	}
	else if (global.tws_part >= 7 && g.ChangeRoom_timer <= 0)
	{
		tws_feat("ENDING: the run card shows for 20 s after the Toad card, then chat's for 25 s, and the credits follow", global.tws_card >= 1190 && global.tws_card <= 1210 && global.tws_card2 >= 1490 && global.tws_card2 <= 1510 && (!instance_exists(global.pc) || global.pc.visible), string(global.tws_card) + " and " + string(global.tws_card2) + " frames, now in " + g.rm_name + ", GameEnd_1B=" + string(instance_exists(Cutscene_GameEnd_1B)));
		tws_shot("after"); tws_finish("ending");
	}
}

/// "soak" mode, 12-25: 100 s of eight chatters typing something random five times a second, nothing cleared in between,
/// a new zone every 14 s, damage on, real deaths. The other modes try one thing at a time; this one looks for crashes and
/// for things left over when effects overlap. A crash shows as "NO RESULT" / not finished. The seed is in the log.
function tws_soak_step() {
	static _zone = ["_TownA_01", "_PalcA_01", "_WestA_0A", "_PalcA_0D", "_DthMt_1F", "_WestA_00"];
	var _t = ++global.tws_et;
	global.tws_prog = 0;
	if (_t == 1)
	{
		global.tws_zone_label = "soak"; global.tws_death_stage = 1;
		g.dev_invState = 0; g.DevTools_state = false;
		randomize(); tws_log("---- soak, seed " + string(random_get_seed()));
		var _all = array_concat(tw_selftest_cases(), tws_zone_cases());
		global.tws_pool = [];
		for (var _i = 0; _i < array_length(_all); _i++)
			if (_all[_i][1] != "denyseq" && string_pos("suggest", _all[_i][0]) != 1 && string_pos("flute", _all[_i][0]) != 1) array_push(global.tws_pool, _all[_i][0]);
		array_push(global.tws_pool, "present", "present coal", "sleigh", "mybad", "needboost", "vote dark party", "steal", "say hello");
		global.tw_nemesis_on = true; global.tw_graves = true; global.tw_mood_mode = 2; global.tw_toast_max = 2; global.tw_help_only = false; global.tw_rl = true;
		global.tws_so = { said : 0, deaths : 0, zones : 0, dead : false, bad : "", mood : 0, last : "" };
		tw_run_set("NEMESIS", "moblin"); tw_run_set("NEMNAME", "STEVE"); tw_run_set("NEM_moblin", 3);
	}
	var _o = global.tws_so;
	global.pc_lives = 3;                                        // every death is a next life, never a game over
	if (g.gui_state == g.gui_state_LEVEL_UP) { g.gui_state = g.gui_state_NONE; f.xp = 0; f.xpPending = 0; }
	// what must hold on every frame
	var _v = 0, _nq = array_length(global.tw_toasts), _tag = 0;
	for (var _p = 0; _p < _nq; _p++) if (global.tw_toasts[_p].age > 0 && global.tw_toasts[_p].wait == 0) _v++;
	with (Enemy) if (variable_instance_exists(id, "tw_nemesis") && tw_nemesis && state == state_NORMAL) _tag++;
	if (_o.bad == "")
	{
		if (_nq > 6 || _v > 2) _o.bad = "queue " + string(_nq) + ", on screen " + string(_v);
		if (instance_number(obj_tw_grave) > 1) _o.bad = "graves " + string(instance_number(obj_tw_grave));
		if (_tag > 1) _o.bad = "nemeses " + string(_tag);
		if (abs(global.tw_mood) > 100) _o.bad = "mood " + string(global.tw_mood);
		if (_o.bad != "") _o.bad += " at frame " + string(_t) + " after !" + _o.last;
	}
	_o.mood = max(_o.mood, abs(global.tw_mood));
	var _dead = (room == rmB_Death);
	if (_dead && !_o.dead) _o.deaths++;
	_o.dead = _dead;
	if (_t < 6000)
	{
		if ((_t mod 12) == 0)
		{
			global.tw_user_cooldown_frames = 0; global.tw_irc_last_cmd = -999999; global.tw_prison_next = 0;
			_o.last = global.tws_pool[irandom(array_length(global.tws_pool) - 1)];
			if (irandom(7) == 0) tws_line("soak" + string(irandom(7)), choose("gg", "boo", "nice", "die", "1", "2", "what is this"));
			else { twitch_irc_handle_line(":soak" + string(irandom(7)) + "!s@tmi.twitch.tv PRIVMSG #z :!" + _o.last); _o.said++; }
		}
		if ((_t mod 840) == 0 && tws_live()) { if (tws_warp(_zone[_o.zones mod array_length(_zone)])) _o.zones++; }
		if (tws_live() && (_t mod 600) == 0 && !global.pc.is_dead) { adjust_stat(-9999, 0); global.pc.is_dead = true; }  // and some deaths for certain
		if (_t == 2000 || _t == 4000) tws_shot(string(_t));
		exit;
	}
	// quiet again: everything has to end by itself or with the clean-up a new life does
	if (_t == 6000) { global.tws_death_stage = 0; global.tw_mood = 0; }
	if (!tws_live() && _t < 7500) { if (_t > 6010) global.tws_et = 6010; if (++_o.zones > 3000) { tws_log("FAIL  [soak]  never playable again, room " + room_get_name(room)); tws_finish("soak"); } exit; }
	if (_t < 6100) exit;
	tw_effects_clear_all(false, false);
	var _leak = tws_leaks({ cucco : pc_is_cucco(), lock : 0 });
	tws_feat("SOAK: nothing left over after the clean-up", _leak == "", _leak);
	tws_feat("SOAK: at most six popups in the queue, one grave, one nemesis, mood in range, on every frame", _o.bad == "", _o.bad);
	tws_feat("SOAK: it really was busy", _o.said > 300 && _o.deaths >= 3, string(_o.said) + " commands, " + string(_o.deaths) + " deaths, " + string(_o.zones) + " zones, strongest mood " + string(round(_o.mood)));
	tws_finish("soak");
}

/// "push" mode: a push block in Link's room, ROOM GRAVES on. 2.1.15 to 2.1.18 stop here with "g.state_NORMAL not set"
/// (the floor probe of tw_grave_safe reaches collide_solid_inst from object g).
function tws_push_step() {
	var _t = ++global.tws_et;
	if (!tws_live())
	{
		if (_t > 900) { tws_log("FAIL  [push]  no live screen in step " + string(global.tws_es)); tws_finish("push"); }
		exit;
	}
	if (global.tws_es == 0)
	{
		if (_t < 30) exit;
		global.tws_zone_label = "push";
		global.tw_graves = true;
		if (!tws_warp("_TownA_6A")) { tws_log("FAIL  [push]  no room _TownA_6A"); tws_finish("push"); exit; }
		tws_stage(1);
		exit;
	}
	if (global.tws_es == 1)
	{
		if (_t < 90) exit;
		var _n = 0;
		with (PushA) _n++;
		tws_log("   [push] room " + g.rm_name + ": " + string(_n) + " push block(s) of its own, solid list " + string(ds_list_size(g.dl_solid_inst)));
		var _i = GameObject_create(global.pc.xl + 40, global.pc.yt, PushA, 1);
		tws_log("   [push] push block put beside Link: " + string(instance_exists(_i)) + ", in the solid list " + string(ds_list_find_index(g.dl_solid_inst, _i) >= 0));
		tws_stage(2);
		exit;
	}
	if (_t == 60) tws_shot("pushblock");
	if (_t < 150) exit;
	var _live = 0;
	with (PushA) if (state == state_NORMAL && ds_list_find_index(g.dl_solid_inst, id) >= 0) _live++;
	tws_feat("PUSH BLOCK: Link stood 150 frames beside a push block with ROOM GRAVES on, no crash", _live > 0 && global.tw_graves, string(_live) + " push block(s) in the solid list, room " + g.rm_name);
	tws_finish("push");
}

/* ---- flag text "music" / "musicflip" (2027-01-01): MUSIC ORDER. Picks are logged as "PICK <theme>: names", the
   checks as PASS / FAIL. Reads the switch as the game loaded it; "musicflip" presses the options row once. ---- */
function tws_music_on() { return variable_global_exists("music_order_fresh") && global.music_order_fresh > 0.5; }

function tws_music_name(_s) {
	if (is_undefined(_s) || !audio_exists(_s)) return string(_s);
	return string_replace(string_replace(audio_get_name(_s), "mus_", ""), "_Body", "");
}

/// called while the autopilot rides title -> file select -> save 1
function tws_music_watch() {
	if (!instance_exists(Audio) || !variable_instance_exists(Audio, "mus_rm_body")) return;
	var _now = room_get_name(room) + " " + tws_music_name(Audio.mus_rm_body);
	if (!variable_global_exists("tws_music_seen")) global.tws_music_seen = "";
	if (_now == global.tws_music_seen || !Audio.mus_rm_body) return;
	global.tws_music_seen = _now;
	tws_log("PICK start " + string(Audio.rm_music_theme) + ": " + _now);
}

function tws_music_picks(_theme, _n) {
	var _line = "";
	repeat (_n) _line += tws_music_name(get_audio_theme_track(_theme)) + " | ";
	tws_log("PICK " + _theme + " (" + string(val(Audio.dm[?_theme+STR_Track+STR_Count])) + " entries): " + _line);
}

/// 600 picks from one theme, checked against the bag's own count: nothing twice inside a bag or twice in a row,
/// every common song once in every full bag
function tws_music_bag_check(_theme) {
	var _key = _theme + "|" + Audio.audio_set, _common = [], _rare = 0;
	var _n = val(Audio.dm[?_theme+STR_Track+STR_Count]);
	for (var _i = 1; _i <= _n; _i++)
	{
		var _s = Audio.dm[?_theme+STR_Track+hex_str(_i)+STR_Body];
		if (is_undefined(_s) || val(Audio.dm[?audio_get_name(_s)+STR_Rando+STR_Value+"02"])) continue;
		if (val(Audio.dm[?audio_get_name(_s)+STR_Rando+STR_Value+"01"])) { _rare++; continue; }
		if (_theme == STR_Title && audio_sound_length(_s) < 20) continue; /* title screens leave short clips out */
		if (!array_contains(_common, _s)) array_push(_common, _s);
	}
	get_audio_theme_track(_theme);
	var _b = global.tw_music_bags[? _key];
	var _bag = _b.bags, _got = [], _full = -1, _dupe = 0, _twice = 0, _short = 0, _fulls = 0, _last = undefined;
	repeat (600)
	{
		var _p = get_audio_theme_track(_theme);
		if (_p == _last) _twice++;
		_last = _p;
		if (_b.bags != _bag)
		{
			if (_full >= 0)
			{
				_fulls++;
				for (var _c = 0; _c < array_length(_common); _c++) if (!array_contains(_got, _common[_c])) { _short++; break; }
			}
			_full = 0; _bag = _b.bags; _got = [];
		}
		if (array_contains(_got, _p)) _dupe++;
		array_push(_got, _p);
	}
	tws_feat("bag " + _theme + ": 600 picks, no song twice in a bag or in a row, full bags hold every common song",
	         _fulls > 1 && _dupe == 0 && _twice == 0 && _short == 0,
	         "common " + string(array_length(_common)) + ", rare entries " + string(_rare) + ", full bags " + string(_fulls)
	         + ", repeats in a bag " + string(_dupe) + ", twice in a row " + string(_twice) + ", bags missing one " + string(_short));
}

/// RANDOM-CUSTOM: a song switched off mid-bag is not picked, switched on again it does not repeat inside the bag
function tws_music_custom_check(_theme) {
	var _was = Audio.audio_set;
	Audio.audio_set = dk_RandomCustom;
	var _first = get_audio_theme_track(_theme), _key = _theme + "|" + Audio.audio_set;
	var _b = global.tw_music_bags[? _key];
	var _n = val(Audio.dm[?_theme+STR_Unique+STR_Track+STR_Count+STR_Music]), _off = [], _offdk = [];
	for (var _i = 1; _i <= _n; _i++)
	{   // switch off every song still waiting in the bag but one
		var _s = val(Audio.dm[?_theme+STR_Unique+STR_Track+STR_Music+hex_str(_i)+STR_Body]);
		var _dk = _theme+hex_str(_i)+STR_Qualified;
		if (_s && val(Audio.dm_random_custom[?_dk]) && array_contains(_b.todo, _s) && array_length(_off) < array_length(_b.todo) - 1)
		{ Audio.dm_random_custom[?_dk] = false; array_push(_off, _s); array_push(_offdk, _dk); }
	}
	var _second = get_audio_theme_track(_theme), _bad = array_contains(_off, _second) ? 1 : 0, _bag = _b.bags, _got = [_first, _second];
	for (var _i = 0; _i < array_length(_offdk); _i++) Audio.dm_random_custom[?_offdk[_i]] = true;
	var _dupe = 0, _back = 0;
	repeat (100)
	{
		var _p = get_audio_theme_track(_theme);
		if (_b.bags != _bag) break;
		if (array_contains(_got, _p)) _dupe++;
		if (array_contains(_off, _p)) _back++;
		array_push(_got, _p);
	}
	tws_feat("custom set " + _theme + ": songs switched off are passed over, back on they play once in the same bag",
	         array_length(_off) > 0 && _bad == 0 && _dupe == 0 && _back == array_length(_off),
	         "pool " + string(_n) + ", switched off " + string(array_length(_off)) + ", picked while off " + string(_bad) + ", came back " + string(_back) + ", repeats " + string(_dupe));
	Audio.audio_set = _was;
}

function tws_music_dice_check() {
	var _og0 = ds_list_write(g.dl_RandomOG);
	random_set_seed(12345);
	var _a = irandom(999999);
	random_set_seed(12345);
	var _s0 = random_get_seed();
	var _themes = [STR_Rauru, STR_Overworld+STR_Standard, STR_Dungeon+hex_str(1), STR_Boss+"01", STR_Title];
	repeat (10) for (var _i = 0; _i < array_length(_themes); _i++)
	{
		get_audio_theme_track(_themes[_i]);
		get_audio_set_by_theme(_themes[_i]);
	}
	var _s1 = random_get_seed();
	var _b = irandom(999999);
	var _on = tws_music_on();
	tws_feat(_on ? "FRESH: 50 track picks and 50 set picks take nothing from the shared dice" : "SAME: the picks draw on the shared dice, as before",
	         _on ? (_a == _b && _s0 == _s1) : (_a != _b),
	         "random_get_seed " + string(_s0) + " -> " + string(_s1) + ", next irandom without picks " + string(_a) + ", after picks " + string(_b));
	tws_feat("the OG dice (g.dl_RandomOG) are as before the picks", ds_list_write(g.dl_RandomOG) == _og0, "ds_list_write compared");
}

/// one randomizer file for save 1 with a fixed seed; the runner compares the written files between the runs
function tws_music_rando() {
	var _m = ds_map_create();
	_m[?STR_Randomize+STR_Item+STR_Locations]  = 1;
	_m[?STR_Randomize+STR_PBAG+STR_Locations]  = 1;
	_m[?STR_Randomize+STR_Key+STR_Locations]   = 1;
	_m[?STR_Randomize+STR_Skill+STR_Locations] = 1;
	_m[?STR_Randomize+STR_Spell+STR_Locations] = 1;
	_m[?STR_Randomize+STR_Spell+STR_Cost]      = 1;
	_m[?STR_Randomize+STR_Level+STR_Cost]      = 1;
	var _json = json_encode(_m);
	ds_map_destroy(_m);
	repeat (1 + (get_timer() mod 97)) irandom(9); // the shared dice stand somewhere else in every run; the seed must settle it
	with (instance_create(0,0,Rando)) { Rando_randomize_file(1, 1, 424242, _json); instance_destroy(); } /* as FileSelect_register_file does */
	tws_log("   rando: seed 424242 written for save 1");
}

function tws_music_step() {
	if (global.tws_t < 30) return;
	if (global.tws_t > 30) { tws_music_jukebox_step(); return; }
	var _towns = STR_Rauru, _ow = STR_Overworld+STR_Standard, _pal = STR_Dungeon+hex_str(1);
	tws_log("---- music: MUSIC ORDER " + (tws_music_on() ? "FRESH" : "SAME") + ", prefs line " + string(tws_pref_flag("_MusicOrder_Fresh")) + ", set loaded " + string(Audio.audio_set));
	if (global.tw_selftest_mode == "musicflip")
	{
		var _om = global.OPTIONS_MENU, _v0 = tws_music_on(), _name = "", _s0 = "", _s1 = "", _avail = false;
		with (_om)
		{
			var _dk = "Other" + hex_str(Other_MUSIC_ORDER);
			_name  = string(val(dm_options[?_dk + STR_Option + STR_Text], ""));
			_s0    = string(val(dm_options[?_dk + STR_State + hex_str(0) + STR_Text], ""));
			_s1    = string(val(dm_options[?_dk + STR_State + hex_str(1) + STR_Text], ""));
			_avail = OptionsMenu_option_is_avail(menu_state_OTHER, Other_MUSIC_ORDER);
			anim_frame = 0; MainOption = 0; draw_rows_count = 0; gui_state_backup = g.gui_state; g.gui_state = g.gui_state_OPTIONS;
			menu_state = menu_state_OTHER; Other_state = Other_state_MAIN; Other_cursor = Other_MUSIC_ORDER; timer = 0; timer2 = 0;
			a_button_pressed = true; Backout_requested = false; OptionsMenu_Other_update(); a_button_pressed = false;
		}
		var _f = tws_pref_flag("_MusicOrder_Fresh");
		tws_feat("MUSIC ORDER row: SAME / FRESH, a press flips it and saves it",
		         _name == "MUSIC ORDER" && _s0 == "SAME" && _s1 == "FRESH" && _avail && tws_music_on() != _v0 && _f == (tws_music_on() ? 1 : 0),
		         "row '" + _name + "' " + _s0 + " / " + _s1 + ", setting " + string(_v0) + " -> " + string(tws_music_on()) + ", prefs line " + string(_f));
		tws_finish("music");
		return;
	}
	var _set = Audio.audio_set;
	Audio.audio_set = STR_Random+"1";
	tws_music_picks(_towns, 14);
	tws_music_picks(_ow, 14);
	tws_music_picks(_pal, 14);
	if (tws_music_on())
	{
		tws_music_bag_check(_towns);
		tws_music_bag_check(_ow);
		tws_music_bag_check(_pal);
		tws_music_bag_check(STR_Title);
		var _short = 0;
		repeat (60) { var _p = get_audio_theme_track(STR_Title); if (audio_sound_length(_p) < 20) _short++; }
		tws_feat("title picks leave the short clips out", _short == 0, "short picks in 60: " + string(_short));
		tws_music_custom_check(_ow);
	}
	tws_music_dice_check();
	Audio.audio_set = _set;
	tws_music_rando();
	var _line = "";
	repeat (6) { tws_say("music random"); _line += string(global.jukebox_idx) + " "; }
	tws_log("PICK chat !music random (track numbers): " + _line);
	_line = "";
	repeat (6) { tws_say("music metalxmas"); _line += string(global.jukebox_idx) + " "; }
	tws_log("PICK chat !music metalxmas (track numbers): " + _line);
	global.tws_music_jb = "";
	global.tws_music_jbl = [];
	global.tw_active = []; /* the chat requests above would hold and replay their own track */
	global.jukebox_on = true;
	global.jukebox_mode = JB_SHUFFLE;
	global.tw_music_hold = false;
	global.jukebox_hold_asset = -1;
	global.jukebox_idx = 0;
	jukebox_play();
}

/// the jukebox on SHUFFLE: its track is stopped every frame, so the game's own auto-advance picks the next one
function tws_music_jukebox_step() {
	if (global.tws_t > 31)
	{
		global.tws_music_jb += string(global.jukebox_idx) + " ";
		array_push(global.tws_music_jbl, global.jukebox_idx);
	}
	if (global.tws_t < 43) { audio_stop_sound(global.jukebox_inst); return; }
	tws_log("PICK jukebox shuffle (track numbers of " + string(global.jukebox_count) + "): " + global.tws_music_jb);
	var _dupe = 0;
	for (var _i = 0; _i < array_length(global.tws_music_jbl); _i++)
		for (var _j = 0; _j < _i; _j++) if (global.tws_music_jbl[_i] == global.tws_music_jbl[_j]) { _dupe++; break; }
	if (tws_music_on()) tws_feat("jukebox shuffle: " + string(array_length(global.tws_music_jbl)) + " tracks in a row, none twice", _dupe == 0, global.tws_music_jb);
	tws_finish("music");
}

/* "rooms" mode: real room changes with the track logged, town and house / overworld / side view / palace / boss room, then
   the same town and overworld with Christmas forced on, the boss set pick, and two pictures of the MUSIC ORDER row. */
function tws_rooms_route() {
	return ["_TownA_01", "_TownA_41", "_TownA_01", "OW", "OW>_WestA", "OW", "OW>_PalcA", "_PalcA_0D", "OW",
	        "xmas", "OW>_TownA", "_TownA_41", "OW", "OW>_TownA"];
}

/// from the overworld: stand on the first map entrance that leads into a room of this kind, as walking onto it does
function tws_rooms_enter(_prefix) {
	if (room != rmC_Overworld_A) return false;
	with (global.OVERWORLD)
	{
		var _k = ds_map_find_first(dm);
		while (!is_undefined(_k))
		{
			var _p = string_pos(STR_Exit, _k), _v = dm[? _k];
			if (_p > 3 && _p + string_length(STR_Exit) - 1 == string_length(_k) && is_string(_v) && string_pos(_prefix, _v) == 1)
			{
				exit_owrc = str_hex(string_copy(_k, 1, _p - 3));
				pc_dir    = str_hex(string_copy(_k, _p - 2, 2));
				enc_reen  = undefined;
				tws_log("   [rooms] map entrance " + _k + " -> " + _v);
				return true;
			}
			_k = ds_map_find_next(dm, _k);
		}
	}
	return false;
}

function tws_rooms_menu() {
	with (global.OPTIONS_MENU)
	{
		anim_frame = 0; MainOption = 0; draw_rows_count = 0;
		gui_state_backup = g.gui_state; g.gui_state = g.gui_state_OPTIONS;
		menu_state = menu_state_MAIN; InputConfigState = InputConfigState_MAIN; InputConfigOption = InputConfigOption_RIGHT;
		timer = 0; sub_state = sub_state_OPENING1;
	}
}

function tws_rooms_step() {
	var _t = ++global.tws_et;
	var _r = tws_rooms_route();
	if (global.tws_es == 0)
	{
		if (!tws_live() || _t < 30) { if (_t > 900) { tws_log("FAIL  [rooms]  no live screen at the start"); tws_finish("rooms"); } exit; }
		global.tws_zone_label = "rooms";
		global.tw_xmas_force = 0;
		global.tw_xmas_music = true;
		tws_feat("MUSIC ORDER is FRESH after loading the seeded prefs", tws_music_on(), "setting " + string(global.music_order_fresh) + ", prefs line now " + string(tws_pref_flag("_MusicOrder_Fresh")) + ", audio set " + string(Audio.audio_set));
		global.tws_ri = 0; global.tws_rsent = false;
		tws_stage(1);
		exit;
	}
	if (global.tws_es == 1)
	{
		if (global.tws_ri >= array_length(_r)) { tws_stage(2); exit; }
		var _goto = _r[global.tws_ri];
		if (_goto == "xmas") { global.tw_xmas_force = 1; tws_log("---- rooms: Christmas forced on"); global.tws_ri++; exit; }
		if (!global.tws_rsent)
		{
			var _sent = (string_pos("OW>", _goto) == 1) ? tws_rooms_enter(string_delete(_goto, 1, 3)) : tws_warp(_goto);
			if (!_sent) { tws_log("FAIL  [rooms]  no room " + _goto); global.tws_ri++; exit; }
			global.tws_rsent = true; global.tws_et = 0;
			exit;
		}
		if (_t < 90) exit;
		var _there = (_goto == "OW") ? (room == rmC_Overworld_A)   /* g.rm_name keeps the last room's name on the map */
		           : (room != rmC_Overworld_A && ((string_pos("OW>", _goto) == 1) ? string_pos(string_delete(_goto, 1, 3), g.rm_name) == 1 : g.rm_name == _goto));
		var _s = Audio.mus_rm_body;
		var _ok = _there && !is_undefined(_s) && _s && audio_exists(_s);
		if (!_ok && _t < 900) exit;
		var _theme = string(Audio.rm_music_theme);
		var _how = _theme + " -> " + tws_music_name(_s);
		var _place = (room == rmC_Overworld_A) ? "the overworld" : g.rm_name;
		if (global.tw_xmas_force == 1)
		{
			var _x = ds_list_find_index(global.dl_Xmas_MUSIC, _s) >= 0;
			tws_feat("XMAS room change " + _goto + " (now " + _place + ")", _ok && _x && ds_map_exists(Audio.dm, "XMAS" + _theme), _how + ", in the Christmas list " + string(_x));
		}
		else tws_feat("room change " + _goto + " (now " + _place + ")", _ok, _how);
		if (_goto == "_PalcA_0D")
		{
			var _set = get_audio_set_by_theme(STR_Boss+"01");
			var _trk = get_audio_theme_track(STR_Boss+"01");
			tws_feat("boss set pick and boss track pick", !is_undefined(_set) && _trk && audio_exists(_trk), "set " + string(_set) + ", track " + tws_music_name(_trk));
		}
		global.tws_ri++; global.tws_rsent = false;
		exit;
	}
	if (global.tws_es == 2)
	{
		global.tw_xmas_force = 0;
		if (!tws_warp("_TownA_01")) { tws_finish("rooms"); exit; }
		tws_stage(3);
		exit;
	}
	if (global.tws_es == 3)
	{
		if (_t < 120 || !tws_live()) { if (_t > 900) { tws_log("FAIL  [rooms]  no live screen for the menu picture"); tws_finish("rooms"); } exit; }
		tws_rooms_menu();
		tws_stage(4);
		exit;
	}
	var _om = global.OPTIONS_MENU;
	if (_t == 80) with (_om) { Other_state = Other_state_MAIN; menu_state = menu_state_OTHER; Other_cursor = Other_MUSIC_ORDER; timer = 0; }
	if (_t == 120) { tws_shot("musicorder_fresh"); global.music_order_fresh = false; }
	if (_t == 140) { tws_shot("musicorder_same"); global.music_order_fresh = true; }
	if (_t == 150) tws_finish("rooms");
}
