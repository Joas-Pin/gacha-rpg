extends SceneTree

func _initialize() -> void:
	create_timer(80.0, true, false, true).timeout.connect(_watchdog)
	call_deferred("_run")

func _watchdog() -> void:
	push_error("Screenshot watchdog: capture did not finish within 65 seconds")
	quit(1)

func _capture(path: String) -> bool:
	await create_timer(0.24).timeout
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(path) != OK:
		push_error("Screenshot failed: " + path)
		return false
	print("Captured: " + path)
	return true

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var folder: String = args[0]
	root.size = Vector2i(960, 540)
	var scene = load("res://main.tscn").instantiate()
	scene.save_path = "user://capture-preview.cfg"
	scene.muted = true
	for suffix in ["",".bak",".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.save_path+suffix))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.save_path + ".settings"))
	root.add_child(scene)
	await process_frame
	if not await _capture(folder + "/75-gateway.png"):
		quit(1)
		return
	scene._home()
	if not await _capture(folder + "/00-inicio.png"):
		quit(1)
		return
	scene.lobby.targets["display"].pressed.emit()
	if not await _capture(folder + "/91-lobby-splash.png"):
		quit(1)
		return
	scene.lobby.targets["display"].pressed.emit()
	scene._campaign()
	if not await _capture(folder + "/01-campanha.png"):
		quit(1)
		return
	scene._open_chronicle()
	if not await _capture(folder + "/38-cronicas.png"):
		quit(1)
		return
	scene._lore_move(1)
	if not await _capture(folder + "/39-dialogo.png"):
		quit(1)
		return
	scene._collection()
	if not await _capture(folder + "/02-colecao.png"):
		quit(1)
		return
	scene._select_hero(10)
	scene._open_gallery()
	if not await _capture(folder + "/17-galeria.png"):
		quit(1)
		return
	scene._close_gallery()
	scene._select_hero(11)
	scene._open_gallery()
	if not await _capture(folder + "/20-umbra-splash.png"):
		quit(1)
		return
	scene._close_gallery()
	scene._hero_story()
	if not await _capture(folder + "/40-historia-heroi.png"):
		quit(1)
		return
	scene._set_filter(0)
	scene._select_hero(12)
	scene._open_gallery()
	if not await _capture(folder + "/50-aurel-premium.png"):
		quit(1)
		return
	scene._close_gallery()
	if not await _capture(folder + "/42-aurel.png"):
		quit(1)
		return
	scene._select_hero(13)
	scene._open_gallery()
	if not await _capture(folder + "/43-seraphine.png"):
		quit(1)
		return
	scene._close_gallery()
	scene._set_filter(3)
	if not await _capture(folder + "/18-filtro-lunar.png"):
		quit(1)
		return
	scene._summon_page()
	if not await _capture(folder + "/03-invocacao.png"):
		quit(1)
		return
	scene.profile.pity = 29
	scene._summon(1)
	await create_timer(0.5).timeout
	if not await _capture(folder + "/06-revelacao.png"):
		quit(1)
		return
	scene._close_reveal()
	scene.profile.gems = 1500
	scene._summon(10)
	if not await _capture(folder + "/46-revelacao-progressiva.png"):
		quit(1)
		return
	scene._skip_reveal()
	if not await _capture(folder + "/19-invocacao-dez.png"):
		quit(1)
		return
	scene._close_reveal()
	scene.profile.heroes[4] = {"level":2,"gear":0,"rank":0,"shards":0}
	scene.profile.heroes[10] = {"level":2,"gear":0,"rank":0,"shards":0}
	var team: Array[int] = [10, 0, 4, 2]
	if not scene.profile.set_team(team):
		push_error("Screenshot fixture: invalid team")
		quit(1)
		return
	scene._formation()
	if not await _capture(folder + "/04-formacao.png"):
		quit(1)
		return
	scene._start()
	scene.timer.stop()
	if not await _capture(folder + "/05-batalha.png"):
		quit(1)
		return
	var rig = scene.portraits[1].get_node_or_null("AstraRig")
	if is_instance_valid(rig):
		rig.pose(1.5,-2.0)
	if not await _capture(folder + "/21-astra-rig.png"):
		quit(1)
		return
	scene._tick()
	if not await _capture(folder + "/09-impacto.png"):
		quit(1)
		return
	scene._show_ultimate(scene.battle.units[1])
	await create_timer(0.16).timeout
	if not await _capture(folder + "/07-ultimate.png"):
		quit(1)
		return
	scene._show_ultimate(scene.battle.units[2])
	await create_timer(0.16).timeout
	if not await _capture(folder + "/15-ultimate-nyx.png"):
		quit(1)
		return
	scene._show_ultimate(scene.battle.units[0])
	await create_timer(0.16).timeout
	if not await _capture(folder + "/16-ultimate-helios.png"):
		quit(1)
		return
	scene.profile.cleared = 12
	scene.profile.stage = 12
	scene._choose_stage(4)
	scene._start()
	scene.timer.stop()
	await create_timer(0.16).timeout
	if not await _capture(folder + "/13-intro-chefe.png"):
		quit(1)
		return
	scene._clear_cutin()
	if not await _capture(folder + "/12-arconte-solar.png"):
		quit(1)
		return
	scene._choose_stage(8)
	scene._start()
	scene.timer.stop()
	scene._clear_cutin()
	if not await _capture(folder + "/10-santuario-lunar.png"):
		quit(1)
		return
	scene._choose_stage(12)
	scene._start()
	scene.timer.stop()
	scene._clear_cutin()
	scene._show_ultimate(scene.battle.units[4])
	await create_timer(0.16).timeout
	if not await _capture(folder + "/14-ultimate-eclipse.png"):
		quit(1)
		return
	scene._clear_cutin()
	if not await _capture(folder + "/11-abismo-eclipse.png"):
		quit(1)
		return
	scene._endgame_page()
	if not await _capture(folder + "/33-desafios.png"):
		quit(1)
		return
	scene._choose_challenge("tower",1)
	scene._presets_page()
	scene._save_preset(0)
	if not await _capture(folder + "/34-equipes.png"):
		quit(1)
		return
	scene._load_preset(0)
	if not await _capture(folder + "/35-formacao-torre.png"):
		quit(1)
		return
	scene._start()
	scene.timer.stop()
	if not await _capture(folder + "/36-torre.png"):
		quit(1)
		return
	scene._leave_battle()
	scene._choose_challenge("survival",1)
	scene._start()
	scene.timer.stop()
	if not await _capture(folder + "/37-sobrevivencia.png"):
		quit(1)
		return
	scene._leave_battle()
	scene._choose_challenge("boss",3)
	scene._start()
	scene.timer.stop()
	scene._clear_cutin()
	if not await _capture(folder + "/41-provacao.png"):
		quit(1)
		return
	scene._leave_battle()
	scene.profile.heroes[12] = {"level":15,"gear":2,"rank":0,"shards":0}
	scene.profile.heroes[13] = {"level":15,"gear":2,"rank":0,"shards":0}
	scene.profile.heroes[7] = {"level":15,"gear":2,"rank":0,"shards":0}
	var expanded_team: Array[int] = [7,0,12,13]
	scene.profile.set_team(expanded_team)
	scene._choose_stage(1)
	scene._start()
	scene.timer.stop()
	if not await _capture(folder + "/44-equipe-expandida.png"):
		quit(1)
		return
	scene.fx_slots[4].show_delta(-42,-8,true,0.65)
	scene.fx_slots[2].strike("dash",1.0,Color("#F4C66B"),0.65)
	scene._camera_focus(2,false,true)
	if not await _capture(folder + "/48-impacto-critico.png"):
		quit(1)
		return
	scene.fx_slots[0].show_delta(24,12,false,0.65)
	scene.fx_slots[0].play("heal",Color("#52D4A5"),0.65)
	if not await _capture(folder + "/49-cura-escudo.png"):
		quit(1)
		return
	scene._reset_motion()
	scene._animate_reaction(0,"defend")
	if not await _capture(folder + "/51-defesa.png"):
		quit(1)
		return
	scene._animate_reaction(4,"defeat")
	if not await _capture(folder + "/52-derrota-pose.png"):
		quit(1)
		return
	scene._reset_motion()
	scene._show_ultimate(scene.battle.units[3])
	await create_timer(0.16).timeout
	if not await _capture(folder + "/45-ultimate-seraphine.png"):
		quit(1)
		return
	scene._clear_cutin()
	scene._set_motion(true)
	if not await _capture(folder + "/47-movimento-reduzido.png"):
		quit(1)
		return
	scene._set_motion(false)
	scene._campaign()
	scene._missions()
	if not await _capture(folder + "/28-missoes.png"):
		quit(1)
		return
	scene.collection_id = 0
	scene._relics()
	if not await _capture(folder + "/29-reliquias.png"):
		quit(1)
		return
	scene._history_page()
	if not await _capture(folder + "/30-historico.png"):
		quit(1)
		return
	scene._tutorial()
	if not await _capture(folder + "/31-guia.png"):
		quit(1)
		return
	scene._backup_page()
	if not await _capture(folder + "/32-backup.png"):
		quit(1)
		return
	scene._settings()
	if not await _capture(folder + "/08-ajustes.png"):
		quit(1)
		return
	scene._diagnostics_page()
	if not await _capture(folder + "/74-desempenho.png"):
		quit(1)
		return
	# Visual-only remote fixture, not a network result.
	scene.live.snapshot = {"gold":600,"gems":500,"stage":1,"cleared":0,"heroes":{"0":{"level":2,"gear":0,"rank":0,"shards":0},"1":{"level":2,"gear":0,"rank":0,"shards":0},"2":{"level":2,"gear":0,"rank":0,"shards":0},"3":{"level":2,"gear":0,"rank":0,"shards":0}},"team":[1,0,2,3]}
	scene.live.revision = 0
	scene.live.live_catalog = {"version":1,"server_time":1796083200000,"day":20788,"login_reward":{"gold":30,"gems":20},"banners":[{"id":"fixture","label":"Crescente Absoluto","featured":13,"ends_at":"2027-01-01T00:00:00Z"}],"events":[{"id":"fixture_event","label":"Vanguarda Celestial","metric":"wins","target":3,"ends_at":"2027-01-01T00:00:00Z","reward":{"gold":150,"gems":50}}]}
	scene.live.live_state = {"pity":{"fixture":12},"events":{"fixture_event":{"count":2,"claimed":false}},"login_day":-1}
	scene._cloud_page("home")
	if not await _capture(folder + "/90-celestial-online.png"):
		quit(1)
		return
	scene.lobby.targets["display"].pressed.emit()
	if not await _capture(folder + "/92-online-lobby-splash.png"):
		quit(1)
		return
	scene.lobby.targets["display"].pressed.emit()
	for tab in ["campaign","heroes","summon","team","missions","history","endgame","events"]:
		scene._cloud_page(tab)
		if not await _capture(folder + "/76-online-" + tab + ".png"):
			quit(1)
			return
	scene.live.social = {"enabled":true,"registered":true,"me":{"id":"fixture","nickname":"Astra Vanguard","cleared":8,"tower":2},"season":"2026-12","day":20788,"friends":[{"id":"friend","nickname":"Lunar Dawn","accepted":1,"direction":"outgoing"}],"players":[{"id":"other","nickname":"Solar Dawn"}],"guild":{"id":"guild","name":"Constelacao","points":300},"membership":{"role":"leader","contributed":100,"last_day":20787},"members":[{"id":"fixture","nickname":"Astra Vanguard","role":"leader","contributed":100},{"id":"friend","nickname":"Lunar Dawn","role":"member","contributed":200}],"applicants":[],"arena":{"rating":1032,"wins":2,"losses":0,"draws":0,"used":1,"limit":5,"defense":[0,1,2,3],"matches":[]},"progression":[{"nickname":"Astra Vanguard","cleared":8,"tower":2}],"rankings":[{"nickname":"Astra Vanguard","rating":1032}],"guilds":[{"name":"Constelacao","points":300,"members":2}]}
	for tab in ["friends","guild","arena","rank","safety"]:
		scene._social_section(tab)
		if not await _capture(folder + "/79-online-social-" + tab + ".png"):
			quit(1)
			return
	var sim = preload("res://battle.gd").new()
	sim.reset([0,1,2,3],[8,8,8,8],1,[2,2,2,2],[0,0,0,0],123)
	var wave: Dictionary = preload("res://combat_replay.gd").record(sim,"campaign",1,1)
	scene.cloud_result = {"waves":[wave]}
	scene._start_cloud_replay()
	scene.timer.stop()
	if not await _capture(folder + "/77-online-replay.png"):
		quit(1)
		return
	scene._leave_battle()
	scene._cloud_page("summon")
	scene.cloud_result = {"id":0,"rarity":preload("res://roster.gd").RARITY[0],"duplicate":false}
	scene._cloud_reveal()
	scene._skip_reveal()
	if not await _capture(folder + "/78-online-reveal.png"):
		quit(1)
		return
	scene._close_reveal()
	scene.live.clear_session()
	for dimensions in [Vector2i(1152,648),Vector2i(1080,540),Vector2i(800,450),Vector2i(1200,540),Vector2i(800,600)]:
		root.size = dimensions
		scene._home()
		await create_timer(0.2).timeout
		var suffix: String = "%dx%d" % [dimensions.x,dimensions.y]
		if root.size != dimensions:
			push_error("Window size mismatch: " + suffix)
			quit(1)
			return
		if not await _capture(folder + "/23-home-" + suffix + ".png"):
			quit(1)
			return
		var lobby_bounds := Rect2(Vector2.ZERO,scene.size).grow(2.0)
		for target_button in scene.lobby.targets.values():
			if not lobby_bounds.encloses(target_button.get_global_rect()) or target_button.size.y < 44:
				push_error("Lobby target outside viewport: " + suffix)
				quit(1)
				return
		for nav_target in scene.nav_buttons.values():
			if not lobby_bounds.encloses(nav_target.get_global_rect()) or nav_target.size.y < 44:
				push_error("Sanctuary navigation outside viewport: " + suffix)
				quit(1)
				return
		if not _lobby_caption_fits(scene):
			push_error("Lobby caption clipped: " + suffix)
			quit(1)
			return
		scene.lobby.targets["display"].pressed.emit()
		if not await _capture(folder + "/93-splash-" + suffix + ".png") or not _lobby_caption_fits(scene) or not _splash_covers_viewport(scene):
			push_error("Splash caption clipped: " + suffix)
			quit(1)
			return
		scene.lobby.targets["display"].pressed.emit()
		for target in ["campaign","collection","summon"]:
			match target:
				"campaign": scene._campaign()
				"collection": scene._collection()
				"summon": scene._summon_page()
			await process_frame
			await process_frame
			var buttons: Array = scene.map_stage_buttons if target == "campaign" else (scene.collection_cards if target == "collection" else scene.summon_buttons)
			var menu_bounds := Rect2(Vector2.ZERO,scene.size).grow(2.0)
			for button in buttons:
				if not menu_bounds.encloses(button.get_global_rect()) or button.size.y < 40:
					push_error("Menu target outside viewport or too small: "+target+" "+suffix+" "+str(button.text))
					quit(1)
					return
			for button in scene.nav_buttons.values():
				if not menu_bounds.encloses(button.get_global_rect()) or button.size.y < 44:
					push_error("Navigation outside viewport: "+suffix)
					quit(1)
					return
			if not await _capture(folder + "/53-"+target+"-"+suffix+".png"):
				quit(1)
				return
		scene._account_page()
		await process_frame
		await process_frame
		var account_bounds := Rect2(Vector2.ZERO,scene.size).grow(2.0)
		if not account_bounds.encloses(scene.account_scroll.get_global_rect()) or not account_bounds.encloses(scene.account_status.get_global_rect()) or scene.account_invite.size.y < 44:
			push_error("Account scroll/status or input target outside logical viewport: " + suffix)
			quit(1)
			return
		scene._choose_stage(1)
		scene._start()
		scene.timer.stop()
		await process_frame
		await process_frame
		var bounds := Rect2(Vector2.ZERO,scene.size).grow(2.0)
		if not bounds.encloses(scene.pause_btn.get_global_rect()) or not bounds.encloses(scene.note.get_global_rect()):
			push_error("Battle controls outside logical viewport: " + suffix)
			quit(1)
			return
		if not await _capture(folder + "/24-battle-" + suffix + ".png"):
			quit(1)
			return
	for suffix in ["",".bak",".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(scene.save_path+suffix))
	print("Screenshot capture completed: 97 screens")
	quit(0)

func _lobby_caption_fits(scene) -> bool:
	var bounds: Rect2 = scene.lobby.get_global_rect().grow(1.0)
	var dock_top: float = scene.nav.get_global_rect().position.y
	for label in [scene.lobby.name_label,scene.lobby.rarity_label]:
		var rect: Rect2 = label.get_global_rect()
		if not bounds.encloses(rect) or rect.end.y > dock_top or label.size.x+1.0 < label.get_combined_minimum_size().x or label.size.y+1.0 < label.get_combined_minimum_size().y:
			return false
	return true

func _splash_covers_viewport(scene) -> bool:
	var viewport_bounds: Rect2 = scene.get_global_rect()
	var background_bounds: Rect2 = scene.backdrop.get_global_rect()
	return scene.lobby.show_splash and not scene.lobby.hero.visible and scene.backdrop.texture == scene.lobby.splash_texture and scene.backdrop.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED and background_bounds.grow(1.0).encloses(viewport_bounds) and scene.nav.visible and scene.lobby.targets["display"].visible
