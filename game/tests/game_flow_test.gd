extends SceneTree
const Style = preload("res://ultimate_style.gd")
const Arena = preload("res://arena_stage.gd")
const Direction = preload("res://combat_direction.gd")
const Motion = preload("res://character_motion.gd")
const Premium = preload("res://premium_ui.gd")
const Art = preload("res://art.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var scene = load("res://main.tscn").instantiate()
	scene.save_path = "user://game-flow-test.cfg"
	scene.muted = true
	for suffix in ["",".bak",".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.save_path+suffix))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.save_path + ".settings"))
	root.add_child(scene)
	await process_frame
	check(scene.page == "gateway", "Mode gateway is initial screen")
	scene._offline_entry()
	check(scene.page == "tutorial","New offline user gets optional guide")
	scene._tutorial_move(1)
	var before_practice: Dictionary = scene.profile._config().get_value("profile","heroes").duplicate(true)
	var practice_gold: int = scene.profile.gold
	scene._practice_start()
	check(scene.page == "practice","Isolated interactive combat practice")
	scene._practice_step()
	check(scene.practice_turns == 1 and scene.profile.gold == practice_gold and scene.profile.heroes == before_practice,"Practice never mutates progression")
	var first_turn: String = scene.practice.history[0]
	scene._practice_start()
	scene._practice_step()
	check(scene.practice.history[0] == first_turn,"Practice uses deterministic seed")
	scene._tutorial()
	scene.tutorial_step = 0
	scene._home()
	check(scene.page == "home", "Offline home remains available")
	check(is_instance_valid(scene.lobby) and not scene.lobby.state["online"] and scene.lobby.model_texture != null,"Celestial lobby uses existing character art")
	check(scene.lobby_shade.visible and not scene.lobby_footer.visible and scene.nav_buttons["home"].custom_minimum_size.y >= 58,"Immersive sanctuary chrome")
	# Opening missions can normalize the UTC day; normalize before testing read-only navigation.
	scene.profile.sync_day()
	var lobby_before: String = scene.profile.export_code()
	check(scene.lobby.splash_available and not scene.lobby.show_splash,"Imported splash exists separately from model")
	scene.lobby.targets["display"].pressed.emit()
	check(scene.lobby.show_splash and not scene.lobby.hero.visible and scene.lobby.rig == null and scene.backdrop.texture == scene.lobby.splash_texture and scene.backdrop.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED,"Splash mode covers root backdrop without duplicate model")
	scene._home()
	check(scene.lobby.show_splash and scene.backdrop.texture == scene.lobby.splash_texture,"Display mode and full-bleed art preserved across navigation")
	scene.lobby.targets["display"].pressed.emit()
	check(not scene.lobby.show_splash and scene.lobby.hero.visible and scene.backdrop.stretch_mode == TextureRect.STRETCH_SCALE and (scene.lobby.rig != null or scene.lobby.shader_material != null),"Model mode restores scenery and visual animation")
	scene._load_settings()
	check(not scene.lobby_splash and scene.profile.export_code() == lobby_before,"Display preference persisted outside gameplay state")
	scene.lobby.targets["missions"].pressed.emit()
	check(scene.page == "missions" and scene.profile.export_code() == lobby_before,"Lobby routing does not mutate profile")
	check(scene.backdrop.stretch_mode == TextureRect.STRETCH_SCALE,"Leaving lobby restores non-splash framing")
	scene._home()
	check(scene.nav.get_index() > scene.body.get_index(),"Bottom navigation")
	for key in scene.nav_buttons:
		var button: Button = scene.nav_buttons[key]
		check(button.icon != null and button.custom_minimum_size.y >= Premium.TOUCH_HEIGHT,"Navigation icon and touch target")
	scene._cycle_feature(1)
	check(scene.home_feature == 1, "Home hero showcase rotates")
	scene._campaign()
	check(scene.page == "campaign", "Campaign opens")
	check(scene.lobby_shade.visible and scene.lobby_footer.visible and scene.nav_buttons["home"].custom_minimum_size.y == 58,"Shared navigation chrome remains consistent")
	check(scene.map_stage_buttons.size() == 12 and not scene.map_stage_buttons[0].disabled and scene.map_stage_buttons[1].disabled,"Map progression gates")
	scene._choose_stage(2)
	check(scene.page == "campaign","Locked stage cannot open")
	check(Premium.stage_state(4,4,5) == "complete" and Premium.stage_state(8,7,8) == "boss","Map states")
	scene.map_stage_buttons[0].pressed.emit()
	check(scene.page == "formation","Map node opens formation")
	scene._campaign()
	scene._open_chronicle()
	check(scene.page == "chronicle" and scene.lore_stage == 1 and scene.lore_line == 0,"Chapter opens")
	scene._lore_move(1)
	check(scene.lore_line == 1,"Dialogue advances")
	scene._lore_move(1)
	check(scene.lore_stage == 1 and scene.lore_line == 1,"Locked chapter cannot open")
	scene._campaign()
	check(scene.nav_buttons["campaign"].has_theme_stylebox_override("normal"), "Active navigation highlighted")
	check(scene.scrim.color.a > 0.4, "Illustrated campaign has dark overlay")
	check(scene.gold_label.text.contains(str(scene.profile.gold)), "Wallet visible")
	scene._collection()
	check(scene.page == "collection", "Collection screen")
	check(scene.collection_cards.size() == 12 and scene.collection_cards[0].icon != null,"Collection thumbnail cards")
	check(Art.thumbnail("astra") == Art.thumbnail("astra") and Art.thumbnails.size() <= Art.THUMB_LIMIT,"Bounded thumbnail reuse")
	scene._set_filter(2)
	check(scene.visible_heroes.size() == 7, "Solar filter")
	scene._set_filter(1)
	check(scene.visible_heroes.size() == 4, "Owned filter")
	scene._set_filter(0)
	check(scene.visible_heroes.size() == 14,"Expanded collection")
	scene._collection_move(1)
	check(scene.collection_page == 1 and scene.collection_id == 12,"Second page available")
	scene._select_hero(13)
	scene._hero_story()
	check(scene.page == "hero_story","New hero dossier")
	scene._collection()
	scene._select_hero(0)
	scene._open_gallery()
	check(is_instance_valid(scene.hero_gallery), "Hero gallery opens")
	scene._close_gallery()
	check(not is_instance_valid(scene.hero_gallery), "Hero gallery closes")
	scene._hero_story()
	check(scene.page == "hero_story","Hero biography opens")
	scene._collection()
	var old_level: int = scene.profile.heroes[0]["level"]
	scene._upgrade("level")
	check(scene.profile.heroes[0]["level"] == old_level + 1, "UI upgrades owned hero")
	scene._summon_page()
	check(scene.summon_buttons.size() == 2 and scene.summon_buttons[0].custom_minimum_size.y >= 44,"Portal touch targets")
	var gems: int = scene.profile.gems
	scene._summon(1)
	check(scene.profile.gems == gems - 100, "UI summon charges crystals")
	check(is_instance_valid(scene.reveal) and scene.last_reveal_ids.size() == 1, "Summon reveals result")
	scene._summon(1)
	check(scene.profile.gems == gems - 100, "Reveal prevents duplicate charge")
	scene._close_reveal()
	check(not is_instance_valid(scene.reveal), "Reveal dismisses")
	scene.profile.gems = 1500
	scene._summon(10)
	check(scene.profile.gems == 500 and scene.reveal_cards.size() == 10, "Ten-pull shows every result and charges once")
	check(scene.reveal_finish_button.disabled and not scene.reveal_skip_button.disabled,"Progressive reveal")
	scene._skip_reveal()
	check(not scene.reveal_finish_button.disabled and scene.reveal_skip_button.disabled,"Skip completes animation")
	for card in scene.reveal_cards:
		check(is_equal_approx(card.get_parent().modulate.a,1.0),"Skip reveals all cards")
	check(scene.profile.gems == 500,"Skip never charges")
	scene._close_reveal()
	scene._choose_stage(1)
	check(scene.page == "formation" and scene.picks.size() == 4, "Formation screen")
	check(scene.formation_pictures.size() == 4, "Four visible formation portraits")
	for i in range(4):
		scene.profile.heroes[i]["level"] = 20
	scene._start()
	check(scene.page == "battle" and scene.labels.size() == 8, "Battle screen")
	scene.timer.stop()
	check(scene.fx_slots.size() == 8 and scene.energy_bars.size() == 8, "Eight visual combat slots")
	await process_frame
	check(scene.stage_slots.size() == 8 and scene.battle_arena.size.y >= 292, "Immersive arena")
	check(scene.turn_ribbon.visible_ids == scene.battle.order and scene.turn_ribbon.visible_ids[0] == scene.battle.actor(),"Turn ribbon reflects engine order")
	for i in range(8):
		check(scene.stage_slots[i].get_parent() == scene.battle_arena and scene.portraits[i].material is ShaderMaterial, "Shared stage and sprite shader")
		check(Rect2(Vector2.ZERO,Vector2.ONE).encloses(Arena.slot_rect(i)), "Normalized arena slot")
		var accessory = scene.portraits[i].get_node_or_null("ConstellationRig")
		check(is_instance_valid(accessory), "Independent magical accessory")
		if is_instance_valid(accessory):
			accessory.pose(1.0,true)
			check(is_equal_approx(accessory.emphasis,1.0), "Accessory attack pose")
	for i in range(8):
		check(scene.unit_huds[i].get_parent() == scene.stage_slots[i],"HUD separate from sprite")
		check(not scene.unit_huds[i].get_global_rect().intersects(scene.portraits[i].get_parent().get_global_rect()),"HUD and sprite regions do not overlap")
	check(Direction.MOTION.size() == 5 and Direction.for_role("Assassino")[0] > Direction.for_role("Guardião")[0],"Class motion profiles")
	var feedback = scene.fx_slots[0].feedback
	scene.fx_slots[0].show_delta(-12,-4,true,0.4)
	check(feedback.visible and feedback.text == "-12 HP! / -4 ESC","Damage and shield feedback")
	scene.fx_slots[0].show_delta(15,0,false,0.4)
	check(scene.fx_slots[0].feedback == feedback and feedback.text == "+15 HP","Reuse feedback for healing")
	scene._camera_focus(0,true,false)
	check(scene.camera_tween != null,"Camera focus initiated")
	check(Style.SIGNATURES.size() == 21 and Style.for_id("astra")[0] != Style.for_id("nyx")[0], "Unique visual profiles")
	var rig = scene.portraits[1].get_node_or_null("AstraRig")
	if OS.get_environment("ASTRAL_SPLASH_ART") == "1":
		check(is_instance_valid(rig), "Pilot rig in default formation")
		if is_instance_valid(rig):
			rig.pose(1.0,-2.0)
			check(is_equal_approx(rig.layers["hair"].rotation_degrees,1.0) and is_equal_approx(rig.layers["lance"].rotation_degrees,-2.0), "Independent layer rotations")
	check(scene._ultimate_cue({"id":"astra","faction":"Solar"}) == "ultimate_astra", "Individual audio signature")
	check(Motion.idle("kael",0.8,0) != Motion.idle("nyx",0.8,0),"Distinct hero idle motion")
	for rate in [1,2,4]:
		scene.speed = rate
		var count: int = scene.battle.history.size()
		scene._animate_actor(0,true)
		check(scene.sprite_motion[0].is_running(),"Attack tween at speed "+str(rate))
		scene._animate_reaction(1,"defend")
		check(scene.sprite_motion[1].is_running(),"Defense tween at speed "+str(rate))
		scene._animate_reaction(2,"defeat")
		check(scene.sprite_motion[2].is_running(),"Defeat tween at speed "+str(rate))
		check(scene.battle.history.size() == count,"Visual motion does not step battle")
		scene._reset_motion()
		for slot in [0,1,2]:
			check(scene.sprite_motion[slot] == null,"Reset clears tween reference")
			check(scene.portraits[slot].position == Vector2.ZERO and scene.portraits[slot].scale == Vector2.ONE and is_zero_approx(scene.portraits[slot].rotation_degrees),"Reset restores neutral pose")
	scene.speed = 1
	scene._tick()
	check(scene.battle.history.size() == 1, "Visual effects do not add turns")
	check(scene.turn_ribbon.visible_ids[0] == scene.battle.actor(),"Turn ribbon updates after action")
	scene._show_ultimate(scene.battle.units[0])
	check(is_instance_valid(scene.cutin) and is_instance_valid(scene.cinematic_layer), "Cinematic overlay created")
	check(scene._role_cue("Assassino") == "dash" and scene._role_cue("Mago") == "cast", "Class sound mapping")
	scene._pause()
	check(not scene.running and not is_instance_valid(scene.cutin) and not is_instance_valid(scene.cinematic_layer), "Pause clears cinematic")
	check(scene.camera_tween == null and scene.backdrop.scale == Vector2.ONE and not feedback.visible,"Pause resets camera and feedback")
	scene._pause()
	scene.timer.stop()
	scene._speed()
	check(scene.speed == 2 and not is_instance_valid(scene.cutin), "Speed clears cinematic")
	scene.timer.stop()
	scene._set_motion(true)
	check(scene.reduce_motion and not is_instance_valid(scene.cinematic_layer), "Reduced motion in battle")
	scene._animate_actor(0,true)
	scene._animate_reaction(1,"defend")
	check(scene.sprite_motion[0] == null and scene.sprite_motion[1] == null,"Reduced motion blocks new pose tweens")
	await process_frame
	for slot in [0,1]:
		check(scene.portraits[slot].position == Vector2.ZERO and scene.portraits[slot].scale == Vector2.ONE and is_zero_approx(scene.portraits[slot].rotation_degrees),"Reduced motion keeps neutral pose")
	scene._camera_focus(0,true,true)
	check(scene.camera_tween == null and scene.backdrop.scale == Vector2.ONE,"Reduced motion disables camera")
	if is_instance_valid(rig):
		check(is_zero_approx(rig.hair_angle) and is_zero_approx(rig.lance_angle), "Reduced motion resets pilot rig")
	for p in scene.portraits:
		check(is_zero_approx(float(p.material.get_shader_parameter("motion"))), "Warp disabled with reduced motion")
		var accessory = p.get_node_or_null("ConstellationRig")
		if is_instance_valid(accessory):
			check(is_zero_approx(accessory.phase) and is_zero_approx(accessory.emphasis), "Accessory reset")
	for fx in scene.fx_slots:
		check(fx.kind.is_empty(), "Reduced motion clears effects")
	var steps: int = 0
	while scene.running and steps < 400:
		scene._tick()
		steps += 1
	check(scene.battle.outcome == "Vitória" and scene.profile.cleared >= 1, "Auto battle awards campaign clear")
	var after: int = scene.profile.gold
	scene._tick()
	check(scene.profile.gold == after, "No double reward")
	scene._campaign()
	check(scene.page == "campaign", "Return to campaign")
	check(scene.profile.records.size() == 1 and scene.profile.totals["Vitória"] == 1,"Battle history recorded once")
	scene.profile.cleared = 12
	scene.profile.stage = 12
	scene._endgame_page()
	check(scene.page == "endgame","Endgame menu")
	scene._choose_challenge("tower",1)
	check(scene.mode == "tower" and scene.page == "formation" and scene.power_label.text.contains("Poder"),"Tower formation and power")
	scene._presets_page()
	scene._save_preset(0)
	scene._load_preset(0)
	check(scene.mode == "tower" and scene.page == "formation","Presets preserve challenge")
	scene._start()
	scene.timer.stop()
	check(scene.page == "battle" and scene.battle_stage == 7,"Tower stage")
	scene._leave_battle()
	check(scene.page == "endgame" and scene.profile.tower_best == 0,"Abandon grants nothing")
	scene._choose_challenge("survival",1)
	scene._start()
	scene.timer.stop()
	steps = 0
	while scene.running and steps < 400:
		scene._tick()
		steps += 1
	check(scene.battle.outcome == "Vitória" and scene.profile.survival_best == 1 and scene.next_wave_btn.visible,"Survival first wave completed")
	var remaining: Array[int] = []
	for i in range(4):
		remaining.append(int(scene.battle.units[i]["hp"]))
	var previous_gold: int = scene.profile.gold
	scene._next_wave()
	scene.timer.stop()
	check(scene.challenge_index == 2 and scene.battle_stage == 7 and scene.running,"Survival advances to next wave")
	for i in range(4):
		check(scene.battle.units[i]["hp"] == remaining[i],"Remaining HP preserved")
	check(scene.profile.gold == previous_gold,"Starting next wave does not grant rewards")
	scene._leave_battle()
	check(scene.profile.survival_best == 1 and scene.profile.cleared == 12,"Abandon preserves completed wave only")
	if OS.get_environment("ASTRAL_VISUAL_ART") == "1":
		for id in [12,13]:
			scene.profile.heroes[id] = {"level":15,"gear":2,"rank":0,"shards":0}
		var team: Array[int] = [1,0,12,13]
		scene.profile.set_team(team)
		scene._choose_stage(1)
		scene._start()
		scene.timer.stop()
		for i in [2,3]:
			var cutout = scene.portraits[i].get_node_or_null("HeroCutoutRig")
			check(is_instance_valid(cutout),"New cutout mounted in battle")
			if is_instance_valid(cutout):
				cutout.pose(1.0,1.0)
		scene._set_motion(true)
		for i in [2,3]:
			var cutout = scene.portraits[i].get_node_or_null("HeroCutoutRig")
			if is_instance_valid(cutout):
				check(is_zero_approx(cutout.cloth_angle) and is_zero_approx(cutout.blade_angle),"Reduced motion resets new cutouts")
		scene._leave_battle()
	scene._missions()
	check(scene.page == "missions","Mission UI opens")
	scene._history_page()
	check(scene.page == "history","History UI opens")
	scene._tutorial()
	for i in range(4):
		scene._tutorial_move(1)
	check(scene.profile.tutorial_seen and scene.page == "home","Tutorial completion")
	scene._offline_entry()
	check(scene.page == "home","Returning traveler bypasses initial guide")
	scene._backup_page()
	scene._export_backup()
	check(scene.backup_input.text.begins_with("ASTRAL2."),"Portable backup UI")
	scene._settings()
	check(scene.page == "settings", "Settings open")
	scene._diagnostics_page()
	check(scene.page == "diagnostics" and scene._diagnostics_text().contains("0.0.41"),"Local diagnostics version")
	var saved_count: int = scene.battle.history.size()
	scene._set_quality(1)
	check(scene.low_power and Engine.max_fps == 30 and scene.battle.history.size() == saved_count,"Economy profile does not step battle")
	scene.low_power = false
	scene._load_settings()
	check(scene.low_power and Engine.max_fps == 30,"Quality persists")
	scene._set_quality(0)
	check(not scene.low_power and Engine.max_fps == 60,"Normal profile restores frame cap")
	scene._settings()
	var offline_before: String = scene.profile.export_code()
	scene._live_page()
	check(scene.page == "live" and scene.live.token.is_empty(),"Opt-in online lab")
	var wire: Dictionary = JSON.parse_string('{"team":[1,0,2,3],"daily_claimed":[1],"achievements":[0,2]}')
	var normalized: Dictionary = scene.live.normalize_profile(wire)
	check(1 in normalized["daily_claimed"] and 2 in normalized["achievements"] and typeof(normalized["team"][0]) == TYPE_INT,"Normalize discrete JSON IDs")
	check(scene.live.normalize_profile({"daily_claimed":[1.5]}).is_empty(),"Reject fractional claim ID")
	check(scene.live.normalize_profile({"achievements":[1,1]}).is_empty(),"Reject duplicate achievement IDs")
	check(not scene.live.normalize_profile({"team":[1,0,2,3]}).is_empty(),"Legacy snapshot without progression arrays accepted")
	check(scene.live.valid_endpoint("https://example.invalid") and scene.live.valid_endpoint("http://127.0.0.1:8787") and not scene.live.valid_endpoint("http://example.invalid") and not scene.live.valid_endpoint("https://example.invalid@evil.invalid"),"Endpoint validation")
	scene._account_page()
	check(scene.page == "account" and scene.account_password.secret and scene.account_recovery.secret and scene.account_invite.secret and is_instance_valid(scene.account_scroll),"Account UI masks secrets")
	scene.live.snapshot = {"gold":123,"gems":456,"stage":1,"cleared":0,"heroes":{"0":{"level":2,"gear":0,"rank":0,"shards":0}},"team":[0,1,2,3]}
	scene.live.revision = 1
	scene._cloud_page("home")
	check(scene.lobby.state["online"] and scene.lobby.state["gold"] == 123 and scene.lobby.state["gems"] == 456,"Remote lobby reads only remote state")
	var offline_feature: int = scene.home_feature
	scene.lobby.targets["next"].pressed.emit()
	check(scene.remote_feature == 1 and scene.home_feature == offline_feature,"Independent showcase selection")
	scene.nav_buttons["campaign"].pressed.emit()
	check(scene.page == "cloud" and scene.cloud_tab == "campaign","Shared navigation preserves online mode")
	scene._cloud_page("home")
	scene._set_motion(true)
	check(not scene.lobby.animated and scene.lobby.hero.scale == Vector2.ONE and is_zero_approx(scene.lobby.hero.rotation),"Reduced motion stops lobby animation and resets pose")
	scene._set_motion(false)
	for tab in ["campaign","heroes","summon","team","missions","history","endgame","events","social"]:
		scene._cloud_page(tab)
		check(scene.page == "cloud" and scene.cloud_tab == tab and scene.gold_label.text.contains("123"),"Remote tab: " + tab)
	check(scene.profile.export_code() == offline_before,"Online lab preserves offline profile")
	scene.live.clear_session()
	scene._settings()
	scene._set_motion(true)
	scene._music_volume(25.0)
	scene._effects_volume(40.0)
	scene.reduce_motion = false
	scene.sound.set_levels(1.0,1.0)
	scene._load_settings()
	check(scene.reduce_motion and is_equal_approx(scene.sound.music_level,0.25) and is_equal_approx(scene.sound.effects_level,0.4), "Settings persist")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.save_path + ".settings"))
	for suffix in ["",".bak",".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.save_path+suffix))
	scene.queue_free()
	await process_frame
	print("Game flow test failures: ", failures)
	quit(1 if failures else 0)
