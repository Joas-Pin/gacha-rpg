extends Control

const Battle = preload("res://battle.gd")
const Journey = preload("res://journey_guide.gd")
const Replay = preload("res://combat_replay.gd")
const Roster = preload("res://roster.gd")
const Profile = preload("res://profile.gd")
const Progression = preload("res://progression.gd")
const Endgame = preload("res://endgame.gd")
const Lore = preload("res://lore.gd")
const Sound = preload("res://sound.gd")
const LiveClient = preload("res://live_client.gd")
const Art = preload("res://art.gd")
const PremiumUI = preload("res://premium_ui.gd")
const CelestialKit = preload("res://ui/themes/celestial_kit.gd")
const CelestialLobby = preload("res://ui/screens/lobby/celestial_lobby.tscn")
const LobbyPresenter = preload("res://ui/presenters/lobby_presenter.gd")
const CombatFX = preload("res://combat_fx.gd")
const CombatDirection = preload("res://combat_direction.gd")
const CharacterMotion = preload("res://character_motion.gd")
const JointPilot = preload("res://joint_pilot.gd")
const CinematicFX = preload("res://cinematic_fx.gd")
const ArenaStage = preload("res://arena_stage.gd")
const UltimateStyle = preload("res://ultimate_style.gd")
const BreatheShader = preload("res://sprite_breathe.gdshader")
const Showcase = preload("res://showcase.gd")
const AstraRig = preload("res://astra_rig.gd")
const HeroCutoutRig = preload("res://hero_cutout_rig.gd")
const TurnRibbon = preload("res://turn_ribbon.gd")
const ConstellationRig = preload("res://constellation_rig.gd")
var battle = Battle.new()
var profile = Profile.new()
var save_path: String = Profile.SAVE_PATH
var body: VBoxContainer
var title_label: Label
var wallet: Label
var note: Label
var nav: HBoxContainer
var timer: Timer
var picks: Array[OptionButton] = []
var labels: Array[Label] = []
var bars: Array[ProgressBar] = []
var portraits: Array[TextureRect] = []
var pause_btn: Button
var speed_btn: Button
var battle_log: RichTextLabel
var running: bool = false
var speed: int = 1
var selected_stage: int = 1
var battle_stage: int = 1
var reward_text: String = ""
var sound: Node
var live: Node
var live_url: LineEdit
var live_token: LineEdit
var live_status: Label
var live_busy: bool = false
var account_name: LineEdit
var account_password: LineEdit
var account_recovery: LineEdit
var account_invite: LineEdit
var account_notice: CheckBox
var account_feedback_category: OptionButton
var account_feedback_rating: OptionButton
var account_privacy_kind: OptionButton
var account_status: Label
var issued_recovery: String = ""
var cloud_tab: String = "campaign"
var cloud_message: String = ""
var cloud_result: Dictionary = {}
var cloud_hero: int = 0
var cloud_picks: Array[OptionButton] = []
var cloud_stage: OptionButton
var social_tab: String = "friends"
var social_input: LineEdit
var social_query: String = ""
var defense_picks: Array[OptionButton] = []
var replay_online: bool = false
var replay_waves: Array = []
var replay_wave: int = 0
var replay_frame: int = 0
var backdrop: TextureRect
var scrim: ColorRect
var nav_buttons: Dictionary = {}
var map_stage_buttons: Array[Button] = []
var collection_cards: Array[Button] = []
var summon_buttons: Array[Button] = []
var gold_label: Label
var crystal_label: Label
var reveal: PanelContainer
var cutin: PanelContainer
var cinematic_layer: Control
var battle_arena: Control
var camera_tween: Tween
var unit_huds: Array[Control] = []
var stage_slots: Array[Control] = []
var idle_phase: float = 0.0
var last_visual_round: int = 0
var formation_pictures: Array[TextureRect] = []
var last_reveal_ids: Array[int] = []
var music_button: Button
var effects_button: Button
var previous_hp: Array[int] = []
var previous_shield: Array[int] = []
var fx_slots: Array[Control] = []
var energy_bars: Array[ProgressBar] = []
var sprite_motion: Array[Tween] = []
var reduce_motion: bool = false
# Presentation settings only; never change battle step timing or RNG.
var low_power: bool = false
var diagnostics_label: Label
var diagnostics_elapsed: float = 0.0
var startup_ui_ms: int = 0
var muted: bool = false
var page: String = "campaign"
var collection_id: int = 0
var collection_filter: int = 0
var visible_heroes: Array[int] = []
var collection_page: int = 0
const COLLECTION_PAGE_SIZE = 12
var hero_gallery: PanelContainer
var page_transition: Tween
var idle_accumulator: float = 0.0
var reveal_cards: Array[Control] = []
var home_feature: int = 0
var remote_feature: int = 0
var lobby_splash: bool = false
var lobby
var mode_label: Label
var lobby_header: PanelContainer
var lobby_footer: PanelContainer
var lobby_shade: TextureRect
var synergy_label: Label
var start_button: Button
var backup_input: TextEdit
var tutorial_step: int = 0
var practice = Battle.new()
var practice_turns: int = 0
var practice_label: Label
var practice_button: Button
var account_scroll: ScrollContainer
var mode: String = "campaign"
var challenge_index: int = 1
var next_wave_btn: Button
var survival_carry: Array[int] = []
var power_label: Label
var lore_stage: int = 1
var lore_line: int = 0
var lore_text: Label
var turn_ribbon: HBoxContainer
var heading_font: FontVariation
var reveal_tween: Tween
var reveal_picture: TextureRect
var reveal_status: Label
var reveal_finish_button: Button
var reveal_skip_button: Button

func _ready() -> void:
	var started: int = Time.get_ticks_msec()
	profile.load_save(save_path)
	selected_stage = profile.stage
	theme = Theme.new()
	theme.default_font_size = 16
	heading_font = FontVariation.new()
	heading_font.base_font = ThemeDB.fallback_font
	heading_font.variation_embolden = 0.35
	theme.set_constant("line_spacing","Label",1)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var kind: String = str({"normal":"idle","hover":"hover","pressed":"active","disabled":"disabled","focus":"focus"}[state])
		theme.set_stylebox(state,"Button",CelestialKit.frame(kind))
	theme.set_color("font_color", "Label", Color("#F4F1E9"))
	theme.set_color("font_outline_color", "Label", Color("#0B1020"))
	theme.set_constant("outline_size", "Label", 3)
	theme.set_color("default_color", "RichTextLabel", Color("#F4F1E9"))
	theme.set_color("font_outline_color", "RichTextLabel", Color("#0B1020"))
	theme.set_constant("outline_size", "RichTextLabel", 3)
	theme.set_color("font_color", "Button", Color("#F4F1E9"))
	theme.set_color("font_disabled_color", "Button", Color("#B1BED2"))
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		theme.set_stylebox(state, "OptionButton", theme.get_stylebox(state, "Button"))
	theme.set_color("font_color", "OptionButton", Color("#F4F1E9"))
	theme.set_stylebox("panel", "PopupMenu", _style(Color("#101A2C"),Color("#B3955D"),8))
	theme.set_stylebox("background", "ProgressBar", _style(Color("#172536"), Color("#263b4e"), 3))
	theme.set_stylebox("fill", "ProgressBar", _style(Color("#51d3ac"), Color("#51d3ac"), 3))
	backdrop = TextureRect.new()
	backdrop.texture = preload("res://assets/celestial.svg")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	scrim = ColorRect.new()
	scrim.color = Color("#0B102055")
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scrim)
	lobby_shade = TextureRect.new()
	lobby_shade.texture = preload("res://assets/ui/celestial/sanctuary_shade.svg")
	lobby_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lobby_shade.stretch_mode = TextureRect.STRETCH_SCALE
	lobby_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lobby_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lobby_shade.hide()
	add_child(lobby_shade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)
	var header_panel := PanelContainer.new()
	lobby_header = header_panel
	header_panel.add_theme_stylebox_override("panel", CelestialKit.frame("panel"))
	root.add_child(header_panel)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header_panel.add_child(header)
	var emblem := TextureRect.new()
	emblem.texture = preload("res://assets/brand/emblem.svg")
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size = Vector2(34,34)
	header.add_child(emblem)
	title_label = _label(header, "ASTRAL • crônicas", 19)
	title_label.clip_text = true
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wallet = _label(header, "", 15)
	wallet.hide()
	mode_label = _label(header,"",12)
	mode_label.add_theme_color_override("font_color",Color("#C8D8F2"))
	gold_label = CelestialKit.currency(header,"gold",Color("#F4C66B"))
	crystal_label = CelestialKit.currency(header,"crystal",Color("#D2BCFF"))
	nav = HBoxContainer.new()
	nav.add_theme_constant_override("separation",4)
	_nav_button("home","Início",_home)
	_nav_button("campaign","Campanha",_campaign)
	_nav_button("collection","Heróis",_collection)
	_nav_button("summon","Invocar",_summon_page)
	_nav_button("formation","Formação",_normal_formation)
	_nav_button("endgame","Desafios",_endgame_page)
	music_button = _button(nav, "Música", _toggle_music)
	_nav_icon(music_button,"music")
	effects_button = _button(nav, "Efeitos", _toggle_audio)
	_nav_icon(effects_button,"effects")
	music_button.hide()
	effects_button.hide()
	_nav_button("settings","Ajustes",_settings)
	body = VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 7)
	root.add_child(body)
	root.add_child(nav)
	var footer := PanelContainer.new()
	lobby_footer = footer
	footer.add_theme_stylebox_override("panel",CelestialKit.open_style(Color("#0B1020CC")))
	root.add_child(footer)
	note = _label(footer, "", 14)
	note.clip_text = true
	timer = Timer.new()
	timer.timeout.connect(_tick)
	add_child(timer)
	sound = Sound.new()
	add_child(sound)
	live = LiveClient.new()
	add_child(live)
	_load_settings()
	_gateway()
	startup_ui_ms = Time.get_ticks_msec() - started
	if profile.recovered:
		note.text = "Progresso recuperado da cópia local de segurança."

func _style(color: Color, border: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	return s

func _label(parent: Container, value: String, size: int = 16) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	if size >= 22 and heading_font != null:
		l.add_theme_font_override("font",heading_font)
	parent.add_child(l)
	return l

func _button(parent: Container, value: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = PremiumUI.TOUCH_HEIGHT if page in ["account","tutorial","practice"] else 40
	b.clip_text = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(_interaction)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _nav_button(key: String, value: String, action: Callable) -> void:
	nav_buttons[key] = _button(nav,value,_route_navigation.bind(key,action))
	CelestialKit.sanctuary_action(nav_buttons[key],key,false,true)

func _route_navigation(key: String, offline_action: Callable) -> void:
	if page == "cloud":
		if live_busy:
			return
		if key == "settings":
			_account_page()
		else:
			_cloud_page(str({"home":"home","campaign":"campaign","collection":"heroes","summon":"summon","formation":"team","endgame":"endgame"}.get(key,"home")))
	else:
		offline_action.call()

func _nav_icon(button: Button,key: String) -> void:
	button.icon = PremiumUI.icon(key)
	button.custom_minimum_size.y = PremiumUI.TOUCH_HEIGHT
	button.add_theme_font_size_override("font_size",13)
	button.add_theme_constant_override("icon_max_width",18)
	button.add_theme_constant_override("h_separation",4)

func _wallet_icon(parent: Container,key: String) -> void:
	var icon := TextureRect.new()
	icon.texture = PremiumUI.icon(key)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(19,19)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)

func _accent(button: Button, tint: Color) -> void:
	button.add_theme_stylebox_override("normal",_style(Color("#24344E"),tint,8))
	button.add_theme_stylebox_override("hover",_style(Color("#384A66"),tint,8))
	button.add_theme_stylebox_override("pressed",_style(Color("#39465B"),tint,8))

func _panel(parent: Container) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", CelestialKit.frame("panel"))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	return v

func _screen(name: String, heading: String) -> void:
	_close_gallery()
	if page_transition != null and page_transition.is_valid():
		page_transition.kill()
	body.modulate.a = 1.0
	if not reduce_motion and not low_power:
		body.modulate.a = 0.48
		page_transition = body.create_tween()
		page_transition.tween_property(body,"modulate:a",1.0,0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	timer.stop()
	running = false
	_reset_motion()
	_close_reveal()
	_clear_cutin()
	page = name
	var sanctuary: bool = page == "home" or (page == "cloud" and cloud_tab == "home")
	lobby_shade.visible = page not in ["battle","gateway","account","live"]
	lobby_footer.visible = not sanctuary
	if lobby_shade.visible:
		lobby_header.add_theme_stylebox_override("panel",CelestialKit.open_style(Color.TRANSPARENT))
	else:
		lobby_header.add_theme_stylebox_override("panel",CelestialKit.frame("panel"))
	scrim.color = Color("#0B102026") if page == "battle" else Color("#0B102077")
	nav.visible = page not in ["battle","gateway","account","live"]
	var selected: String = str({"home":"home","campaign":"campaign","heroes":"collection","summon":"summon","team":"formation","endgame":"endgame"}.get(cloud_tab,"")) if page == "cloud" else name
	for key in nav_buttons:
		var btn: Button = nav_buttons[key]
		CelestialKit.sanctuary_action(btn,str(key),key == selected,true)
		if key == "settings":
			btn.text = "Conta" if page == "cloud" else "Ajustes"
			# Same navigation emblem across screens; only the destination label changes.
		btn.disabled = page == "cloud" and live_busy
	# Reset the full-bleed splash framing when leaving the sanctuary.
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.texture = Art.challenge_background(mode,battle_stage) if page == "battle" else (Art.background(selected_stage) if page in ["campaign","formation","home"] else preload("res://assets/celestial.svg"))
	lobby = null
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	title_label.text = "SANTUÁRIO CELESTIAL" if sanctuary else "ASTRAL  •  " + heading
	title_label.add_theme_color_override("font_color", Color("#F4C66B"))
	if sound != null and not muted:
		sound.select_music("chronicle" if name in ["chronicle","hero_story"] else ("boss" if name == "battle" and battle_stage % 4 == 0 else (("endgame" if mode != "campaign" else "battle") if name == "battle" else ("summon" if name == "summon" else ("campaign" if name == "campaign" else "menu")))))
	note.text = "Astral: Crônicas  |  Auto-battle RPG"
	_wallet()

func _wallet() -> void:
	var remote_mode: bool = page == "cloud" or (page == "battle" and replay_online)
	mode_label.text = "ONLINE" if remote_mode else ("JORNADA" if page in ["gateway","live","account"] else "OFFLINE")
	if page in ["gateway","live","account","cloud"] or (page == "battle" and replay_online):
		var remote: Dictionary = live.snapshot
		gold_label.text = "Ouro online %d" % int(remote.get("gold",0)) if page == "cloud" or replay_online else "Perfil separado"
		crystal_label.text = "Cristais %d" % int(remote.get("gems",0)) if page == "cloud" or replay_online else ""
		return
	wallet.text = "Ouro %d  |  Cristais %d" % [profile.gold, profile.gems]
	gold_label.text = "Ouro %d" % profile.gold
	crystal_label.text = "Cristais %d" % profile.gems

func _persist() -> void:
	if replay_online:
		return
	if not profile.save(save_path):
		note.text += " | Falha ao salvar neste dispositivo."
	_wallet()

func _feature(parent: Container, id: String, tint: Color, minimum_height: int, splash_art: bool = false) -> TextureRect:
	var holder := Control.new()
	holder.custom_minimum_size.y = minimum_height
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	var ornament := Showcase.new()
	ornament.tint = tint
	ornament.animated = not reduce_motion
	holder.add_child(ornament)
	ornament.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var image := TextureRect.new()
	image.texture = Art.splash(id) if splash_art else Art.texture(id)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return image

func _home() -> void:
	replay_online = false
	mode = "campaign"
	_screen("home","Santuário")
	_show_lobby(false)

func _show_lobby(online: bool) -> void:
	var state: Dictionary = LobbyPresenter.remote(live.snapshot,live.username,cloud_message,not live.pending_key.is_empty(),live_busy,live.revision) if online else LobbyPresenter.local(profile)
	var feature: int = remote_feature if online else home_feature
	state["featured"] = Roster.FEATURED[feature]
	state["animate"] = not reduce_motion and not low_power
	state["splash"] = lobby_splash
	backdrop.texture = Art.background(int(state["stage"]))
	scrim.color = Color("#0B102018")
	lobby = CelestialLobby.instantiate()
	lobby.configure(state)
	lobby.destination.connect(_lobby_destination.bind(online))
	body.add_child(lobby)
	_apply_lobby_backdrop()
	if online:
		note.text = "ONLINE • revisão %d | servidor autoritativo" % live.revision
	else:
		note.text = "OFFLINE • progresso neste aparelho"

func _apply_lobby_backdrop() -> void:
	if not is_instance_valid(lobby):
		return
	# The illustration replaces the scene background, below scrim and all controls.
	backdrop.scale = Vector2.ONE
	backdrop.pivot_offset = Vector2.ZERO
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if lobby.show_splash else TextureRect.STRETCH_SCALE
	backdrop.texture = lobby.splash_texture if lobby.show_splash else Art.background(int(lobby.state["stage"]))

func _lobby_destination(key: String, online: bool) -> void:
	if online != (page == "cloud") or (online and live_busy):
		return
	if key == "display":
		if is_instance_valid(lobby) and lobby.splash_available:
			lobby_splash = not lobby.show_splash
			lobby.set_display(lobby_splash)
			_apply_lobby_backdrop()
			_save_settings()
		return
	if key == "previous" or key == "next":
		var direction: int = -1 if key == "previous" else 1
		if online:
			remote_feature = posmod(remote_feature+direction,Roster.FEATURED.size())
			_cloud_page("home")
		else:
			_cycle_feature(direction)
		return
	if online:
		match key:
			"refresh": _cloud_refresh()
			"retry": _cloud_retry()
			"account": _account_page()
			"mode": _home()
			_: _cloud_page(key)
	else:
		match key:
			"campaign": _campaign()
			"summon": _summon_page()
			"missions": _missions()
			"history": _history_page()
			"guide": _tutorial()
			"mode": _gateway()

func _progress(parent: Container, value: int, maximum: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = maximum
	bar.value = value
	bar.show_percentage = false
	parent.add_child(bar)
	return bar

func _cycle_feature(direction: int) -> void:
	home_feature = posmod(home_feature+direction,Roster.FEATURED.size())
	_home()

func _campaign() -> void:
	mode = "campaign"
	selected_stage = clampi(selected_stage,1,profile.stage)
	_screen("campaign", "Campanha")
	var regions := HBoxContainer.new()
	regions.add_theme_constant_override("separation",8)
	regions.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(regions)
	map_stage_buttons.clear()
	for region in range(3):
		var column := _panel(regions)
		var tint: Color = [PremiumUI.GOLD,PremiumUI.LUNAR,PremiumUI.ECLIPSE][region]
		var chapter := _label(column,"CAPÍTULO %02d" % (region+1),12)
		chapter.modulate = tint
		var heading := _label(column,Art.LOCATIONS[region],20)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.modulate = tint
		var vista := TextureRect.new()
		vista.texture = Art.background(region*4+1)
		vista.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vista.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		vista.custom_minimum_size.y = 82
		vista.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(vista)
		_thin_bar(_progress(column,clampi(profile.cleared-region*4,0,4),4),tint,5)
		for i in range(region*4+1,region*4+5):
			var row := HBoxContainer.new()
			column.add_child(row)
			var marker := _label(row,"◆" if i <= profile.cleared else "◇",14)
			marker.modulate = tint if i <= profile.stage else Color("#738094")
			var state: String = "Concluída" if i <= profile.cleared else ("Bloqueada" if i > profile.stage else "Disponível")
			var label: String = "%02d  %s  •  %s" % [i,"CHEFE" if i % 4 == 0 else "Fase",state]
			var b := _button(row,label,_choose_stage.bind(i))
			b.icon = PremiumUI.icon(PremiumUI.stage_state(i,profile.cleared,profile.stage))
			b.add_theme_constant_override("icon_max_width",18)
			b.add_theme_font_size_override("font_size",13)
			b.custom_minimum_size.y = 42
			b.disabled = i > profile.stage
			b.tooltip_text = str(Lore.STAGES[i-1][0])
			if not b.disabled:
				_accent(b,tint)
			map_stage_buttons.append(b)
	var actions := HBoxContainer.new()
	body.add_child(actions)
	_accent(_button(actions,"Formação para fase %d" % selected_stage,_formation),Color("#F4C66B"))
	_button(actions,"Crônicas da jornada",_open_chronicle)
	note.text = "Vitória: ouro. Primeira vitória: +100 cristais e próxima fase."
	if profile.cleared == 12:
		note.text = "Campanha concluída! Repita fases para melhorar seus heróis."

func _choose_stage(stage_id: int) -> void:
	if stage_id < 1 or stage_id > profile.stage:
		return
	mode = "campaign"
	selected_stage = stage_id
	_formation()

func _portrait(parent: Container, id: String, size: int) -> TextureRect:
	var p := TextureRect.new()
	p.texture = Art.texture(id)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.custom_minimum_size = Vector2(size, size)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

func _filtered_heroes() -> Array[int]:
	var ids: Array[int] = []
	for id in range(Roster.HEROES.size()):
		var hero: Array = Roster.HEROES[id]
		if collection_filter == 1 and not profile.owns(id):
			continue
		if collection_filter == 2 and hero[2] != "Solar":
			continue
		if collection_filter == 3 and hero[2] != "Lunar":
			continue
		ids.append(id)
	return ids

func _set_filter(index: int) -> void:
	collection_filter = clampi(index,0,3)
	collection_page = 0
	_collection()

func _collection() -> void:
	_screen("collection","Heróis")
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",8)
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(line)
	var list := _panel(line)
	var detail := _panel(line)
	list.get_parent().size_flags_stretch_ratio = 1.08
	detail.get_parent().size_flags_stretch_ratio = 1.0
	var filter := OptionButton.new()
	for label in ["Todos os heróis","Obtidos","Ordem Solar","Ordem Lunar"]:
		filter.add_item(label)
	filter.select(collection_filter)
	filter.custom_minimum_size.y = 40
	list.add_child(filter)
	filter.item_selected.connect(_set_filter)
	visible_heroes = _filtered_heroes()
	var pages: int = maxi(1,ceili(float(visible_heroes.size())/COLLECTION_PAGE_SIZE))
	collection_page = clampi(collection_page,0,pages-1)
	var page_ids: Array[int] = []
	page_ids.assign(visible_heroes.slice(collection_page*COLLECTION_PAGE_SIZE,(collection_page+1)*COLLECTION_PAGE_SIZE))
	if not collection_id in page_ids and not page_ids.is_empty():
		collection_id = page_ids[0]
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_child(grid)
	collection_cards.clear()
	for id in page_ids:
		var h: Array = Roster.HEROES[id]
		var b := _button(grid,"%s\n%s%s" % [h[1],Roster.RARITY[id],"" if profile.owns(id) else " • Bloq."],_select_hero.bind(id))
		b.icon = Art.thumbnail(h[0])
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(83,75)
		b.tooltip_text = "%s • %s • %s" % [h[1],h[2],h[3]]
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",12)
		b.add_theme_color_override("font_color",_rarity_color(Roster.RARITY[id]))
		for state in ["normal","hover","pressed"]:
			b.add_theme_stylebox_override(state,PremiumUI.rarity_style(_rarity_color(Roster.RARITY[id]),id == collection_id,profile.owns(id),state))
		collection_cards.append(b)
	var pagination := HBoxContainer.new()
	list.add_child(pagination)
	_button(pagination,"‹",_collection_move.bind(-1)).disabled = collection_page == 0
	var count := _label(pagination,"%d/%d obtidos • %d/%d" % [profile.heroes.size(),Roster.HEROES.size(),collection_page+1,pages],13)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(pagination,"›",_collection_move.bind(1)).disabled = collection_page >= pages-1
	var hero: Array = Roster.HEROES[collection_id]
	var tint: Color = _rarity_color(Roster.RARITY[collection_id])
	var info := HBoxContainer.new()
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(info)
	var art := VBoxContainer.new()
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(art)
	_feature(art,hero[0],tint,100)
	_button(art,"Ver arte",_open_gallery).custom_minimum_size.y = 34
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation",4)
	info.add_child(text)
	var hero_title := _label(text,"%s • %s" % [hero[1],Roster.RARITY[collection_id]],22)
	hero_title.modulate = tint
	_label(text,"%s | %s" % [hero[2],hero[3]],14)
	var skill_title := HBoxContainer.new()
	text.add_child(skill_title)
	_wallet_icon(skill_title,"ultimate")
	_label(skill_title,"ULTIMATE",12).modulate = tint
	var skill := _label(text,str(hero[8]),15)
	skill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var owned: Dictionary = profile.heroes.get(collection_id,{"level":1,"gear":0,"rank":0,"shards":0})
	var unit: Dictionary = Roster.make_unit(hero,0,0,owned["level"])
	var bonus: Dictionary = profile.relic_bonus(collection_id)
	_stat_line(text,"hp","HP",unit["hp"]+owned["rank"]*12+bonus["hp"])
	_stat_line(text,"atk","ATK",unit["atk"]+owned["gear"]*3+owned["rank"]*2+bonus["atk"])
	_stat_line(text,"def","DEF",unit["def"]+owned["gear"]+bonus["def"])
	if not profile.owns(collection_id):
		_label(detail,"Não obtido • atributos base, nível 1.",14)
		_accent(_button(detail,"Ir ao portal",_summon_page),tint)
		return
	_label(detail,"Nv. %d | Equip. +%d | Ascensão %d | Frag. %d" % [owned["level"],owned["gear"],owned["rank"],owned["shards"]],14)
	var l := _button(detail,"Treinar | %d ouro" % profile.level_cost(collection_id),_upgrade.bind("level"))
	l.disabled = owned["level"] >= 20 or profile.gold < profile.level_cost(collection_id)
	var upgrades := HBoxContainer.new()
	detail.add_child(upgrades)
	var e := _button(upgrades,"Equip. | %d ouro" % profile.gear_cost(collection_id),_upgrade.bind("gear"))
	e.disabled = owned["gear"] >= 5 or profile.gold < profile.gear_cost(collection_id)
	_button(upgrades,"Relíquias",_relics)
	var r := _button(upgrades,"Ascender | 3 frag.",_upgrade.bind("rank"))
	r.disabled = owned["rank"] >= 3 or owned["shards"] < 3

func _stat_line(parent: Container,key: String,label: String,value: int) -> void:
	var line := HBoxContainer.new()
	parent.add_child(line)
	_wallet_icon(line,key)
	var caption := _label(line,label,13)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(line,str(value),15)

func _open_gallery() -> void:
	_close_gallery()
	var hero: Array = Roster.HEROES[collection_id]
	var tint: Color = _rarity_color(Roster.RARITY[collection_id])
	hero_gallery = PanelContainer.new()
	add_child(hero_gallery)
	hero_gallery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero_gallery.add_theme_stylebox_override("panel",_style(Color("#0B1020"),tint,12))
	var col := VBoxContainer.new()
	hero_gallery.add_child(col)
	var heading := _label(col,"%s  •  %s  •  %s" % [hero[1],Roster.RARITY[collection_id],hero[2]],27)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.modulate = tint
	_feature(col,hero[0],tint,220,true)
	var skill := _label(col,str(hero[3])+"  |  "+str(hero[8]),18)
	skill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var actions := HBoxContainer.new()
	col.add_child(actions)
	_button(actions,"História e habilidade",_hero_story)
	_button(actions,"Voltar à coleção",_close_gallery)

func _close_gallery() -> void:
	if is_instance_valid(hero_gallery):
		remove_child(hero_gallery)
		hero_gallery.queue_free()
	hero_gallery = null

func _collection_move(direction: int) -> void:
	collection_page += direction
	_collection()

func _select_hero(id: int) -> void:
	collection_id = id
	var index: int = _filtered_heroes().find(id)
	if index >= 0:
		collection_page = floori(float(index)/COLLECTION_PAGE_SIZE)
	_collection()

func _upgrade(kind: String) -> void:
	if profile.upgrade(collection_id, kind):
		_collection()
		note.text = "Herói melhorado."
		_persist()
		_cue("upgrade")

func _summon_page() -> void:
	_screen("summon", "Invocação")
	var showcase := HBoxContainer.new()
	showcase.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(showcase)
	var hero_panel := _panel(showcase)
	hero_panel.get_parent().size_flags_stretch_ratio = 1.3
	_feature(hero_panel,"seraphine",Color("#B39AF3"),170,true)
	var featured := _label(hero_panel, "SERAPHINE • SSR", 23)
	featured.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	featured.modulate = _rarity_color("SSR")
	var panel := _panel(showcase)
	var portal_title := _label(panel,"PORTAL DAS CONSTELAÇÕES",22)
	portal_title.modulate = PremiumUI.GOLD
	portal_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var odds := HBoxContainer.new()
	panel.add_child(odds)
	for entry in [["R","70%"],["SR","25%"],["SSR","5%"]]:
		var rarity_label := _label(odds,"%s %s" % entry,18)
		rarity_label.modulate = _rarity_color(entry[0])
		rarity_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rarity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(panel,"Destaque sem taxa aumentada. Divisão uniforme por raridade.",13)
	_label(panel,"Por herói: R %.2f%% | SR %.2f%% | SSR %.2f%% (fora da garantia)" % [70.0/Roster.pool_for("R").size(),25.0/Roster.pool_for("SR").size(),5.0/Roster.pool_for("SSR").size()],13)
	_label(panel, "Garantia SSR na 30ª tentativa.", 15)
	_label(panel, "Garantia: %d / 30 • Duplicatas: fragmentos." % profile.pity, 15)
	var pity_bar := ProgressBar.new()
	pity_bar.max_value = 30
	pity_bar.value = profile.pity
	pity_bar.show_percentage = false
	pity_bar.custom_minimum_size.y = 9
	pity_bar.add_theme_stylebox_override("fill",_style(Color("#F2CB71"),Color("#F2CB71"),3))
	panel.add_child(pity_bar)
	_label(panel, "Somente cristais obtidos no jogo.", 15)
	summon_buttons.clear()
	var b := _button(panel, "Invocar 1 | 100 cristais", _summon.bind(1))
	b.icon = PremiumUI.icon("crystal")
	b.custom_minimum_size.y = 48
	summon_buttons.append(b)
	b.disabled = profile.gems < 100
	_accent(b,Color("#F4C66B"))
	var ten := _button(panel, "Invocar 10 | 1000 cristais", _summon.bind(10))
	ten.icon = PremiumUI.icon("summon")
	ten.custom_minimum_size.y = 48
	_accent(ten,PremiumUI.LUNAR)
	summon_buttons.append(ten)
	ten.disabled = profile.gems < 1000

func _summon(count: int) -> void:
	if count not in [1, 10] or profile.gems < count * Profile.SUMMON_COST or is_instance_valid(reveal):
		return
	var results: Array[String] = []
	last_reveal_ids.clear()
	var best: int = -1
	var priority: Dictionary = {"R":0,"SR":1,"SSR":2}
	for i in range(count):
		var drop: Dictionary = profile.summon()
		var id: int = int(drop["id"])
		last_reveal_ids.append(id)
		if best < 0 or priority[drop["rarity"]] > priority[Roster.RARITY[best]]:
			best = id
		results.append("%s %s%s" % [Roster.HEROES[id][1],drop["rarity"]," (+1 frag.)" if drop["duplicate"] else " (novo)"])
	_summon_page()
	_persist()
	_show_reveal(best, results)
	_cue("summon_" + Roster.RARITY[best].to_lower())

func _show_reveal(id: int, results: Array[String]) -> void:
	_close_reveal()
	var rarity: String = Roster.RARITY[id]
	var tint: Color = _rarity_color(rarity)
	reveal = PanelContainer.new()
	add_child(reveal)
	reveal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reveal.add_theme_stylebox_override("panel",_style(Color("#0B1020"),tint,12))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",6)
	reveal.add_child(column)
	var top := _label(column,("CONSTELAÇÃO LENDÁRIA" if rarity == "SSR" else "PORTAL") + "  •  " + rarity,22)
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.modulate = tint
	var line := HBoxContainer.new()
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(line)
	var art := VBoxContainer.new()
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(art)
	var picture := _feature(art,Roster.HEROES[id][0],tint,150,true)
	reveal_picture = picture
	var name_label := _label(art,str(Roster.HEROES[id][1]),27)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.modulate = tint
	var list := _panel(line)
	list.get_parent().size_flags_stretch_ratio = 1.35
	var heading := _label(list,"RESULTADO  •  %d invocação(ões)" % results.size(),16)
	heading.modulate = tint
	var grid := GridContainer.new()
	grid.columns = 5 if results.size() > 1 else 1
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_child(grid)
	reveal_cards.clear()
	for i in range(results.size()):
		var drop_id: int = last_reveal_ids[i]
		var drop_rarity: String = Roster.RARITY[drop_id]
		var card := _panel(grid)
		card.get_parent().add_theme_stylebox_override("panel",_style(Color("#172139"),_rarity_color(drop_rarity),5))
		card.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
		var p := _portrait(card,Roster.HEROES[drop_id][0],38)
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var n := _label(card,str(Roster.HEROES[drop_id][1]),12)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.modulate = _rarity_color(drop_rarity)
		_label(card,drop_rarity+(" +frag." if results[i].contains("frag.") else " Novo"),11)
		reveal_cards.append(card)
	reveal_status = _label(column,"",14)
	reveal_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var actions := HBoxContainer.new()
	column.add_child(actions)
	reveal_skip_button = _button(actions,"Pular animação",_skip_reveal)
	reveal_finish_button = _button(actions,"Continuar",_close_reveal)
	_accent(reveal_finish_button,tint)
	if reduce_motion:
		_complete_reveal()
		return
	reveal_status.text = "Revelando constelações..."
	reveal_finish_button.disabled = true
	picture.modulate.a = 0.45
	reveal_tween = reveal.create_tween()
	reveal_tween.tween_property(picture,"modulate:a",1.0,0.40 if rarity == "SSR" else 0.22)
	for card in reveal_cards:
		var panel: Control = card.get_parent()
		panel.modulate.a = 0.12
		reveal_tween.tween_property(panel,"modulate:a",1.0,0.065)
	reveal_tween.tween_callback(_complete_reveal)

func _complete_reveal() -> void:
	if not is_instance_valid(reveal):
		return
	if is_instance_valid(reveal_picture):
		reveal_picture.modulate.a = 1.0
	for card in reveal_cards:
		if is_instance_valid(card):
			card.get_parent().modulate.a = 1.0
	reveal_status.text = "Resultados registrados. Confira sua coleção."
	reveal_finish_button.disabled = false
	reveal_skip_button.disabled = true

func _skip_reveal() -> void:
	if reveal_tween != null and reveal_tween.is_valid():
		reveal_tween.kill()
	_complete_reveal()

func _close_reveal() -> void:
	if reveal_tween != null and reveal_tween.is_valid():
		reveal_tween.kill()
	reveal_tween = null
	if is_instance_valid(reveal):
		remove_child(reveal)
		reveal.queue_free()
	reveal = null
	reveal_cards.clear()

func _normal_formation() -> void:
	mode = "campaign"
	selected_stage = clampi(selected_stage,1,profile.stage)
	_formation()

func _formation() -> void:
	_screen("formation", "Formação • "+Endgame.title(mode,selected_stage if mode == "campaign" else challenge_index))
	picks.clear()
	formation_pictures.clear()
	var roster_panel := _panel(body)
	for i in range(4):
		var line := HBoxContainer.new()
		roster_panel.add_child(line)
		line.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var pos := _label(line, "Frente %d" % (i+1) if i < 2 else "Retaguarda %d" % (i-1))
		pos.custom_minimum_size.x = 140
		formation_pictures.append(_portrait(line,Roster.HEROES[profile.team[i]][0],48))
		var pick := OptionButton.new()
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.custom_minimum_size.y = 42
		for id in range(Roster.HEROES.size()):
			if profile.owns(id):
				var h: Array = Roster.HEROES[id]
				pick.add_item("%s | %s | %s | Nv.%d" % [h[1],h[2],h[3],profile.heroes[id]["level"]], id)
				if id == profile.team[i]:
					pick.select(pick.item_count - 1)
		line.add_child(pick)
		picks.append(pick)
		pick.item_selected.connect(_formation_changed)
	synergy_label = _label(roster_panel, "", 15)
	synergy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	body.add_child(row)
	power_label = _label(row,"",14)
	power_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(row,"Equipes salvas",_presets_page).custom_minimum_size.y = 32
	start_button = _button(body, "Iniciar batalha automática", _start)
	_accent(start_button,Color("#F4C66B"))
	_formation_changed(0)

func _ids() -> Array[int]:
	var ids: Array[int] = []
	for pick in picks:
		ids.append(pick.get_selected_id())
	return ids

func _formation_changed(_idx: int) -> void:
	var ids: Array[int] = _ids()
	var counts: Dictionary = {"Solar":0,"Lunar":0}
	for i in range(ids.size()):
		var id: int = ids[i]
		counts[Roster.HEROES[id][2]] += 1
		formation_pictures[i].texture = Art.texture(Roster.HEROES[id][0])
	var valid: bool = profile.set_team(ids)
	start_button.disabled = not valid
	var solar: int = Battle.faction_bonus(counts["Solar"])
	var lunar: int = Battle.faction_bonus(counts["Lunar"])
	var bonds: Array[String] = []
	for pair in Roster.PAIRS:
		if ids.has(pair[0]) and ids.has(pair[1]):
			bonds.append(pair[2])
	synergy_label.text = "Solar +%d%% ATK | Lunar +%d%% DEF | Vínculos: %s" % [solar,lunar,", ".join(bonds)] if valid else "Escolha quatro heróis distintos."
	power_label.text = "Poder estimado: %d" % _estimate_power(ids) if valid else "Poder: indisponível"
	if valid:
		note.text = "Frente: guardiões +15% DEF | Retaguarda: magos/suportes +5% ATK | Assassinos visam retaguarda."
		_persist()

func _thin_bar(bar: ProgressBar, tint: Color, thickness: int) -> void:
	bar.custom_minimum_size.y = thickness
	for state in ["background","fill"]:
		var style := StyleBoxFlat.new()
		style.bg_color = tint if state == "fill" else Color("#26354A")
		style.set_corner_radius_all(2)
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		style.content_margin_left = 0
		style.content_margin_right = 0
		bar.add_theme_stylebox_override(state,style)

func _start() -> void:
	var ids: Array[int] = _ids()
	if not profile.set_team(ids):
		return
	survival_carry.clear()
	_launch(ids)

func _launch(ids: Array[int]) -> void:
	replay_online = false
	var index: int = selected_stage if mode == "campaign" else challenge_index
	if not profile.can_challenge(mode,index):
		return
	if mode == "survival" and index > 1 and survival_carry.size() != 4:
		return
	var levels: Array[int] = []
	var gear: Array[int] = []
	var ranks: Array[int] = []
	var relics: Array[Dictionary] = []
	var bonds: Array[int] = []
	for id in ids:
		levels.append(profile.heroes[id]["level"])
		gear.append(profile.heroes[id]["gear"])
		ranks.append(profile.heroes[id]["rank"])
		relics.append(profile.relic_bonus(id))
		bonds.append(profile.affinity_shield(id,ids))
	battle_stage = Endgame.stage_for(mode,index)
	if not battle.reset(ids, levels, battle_stage, gear, ranks, randi(),relics,Endgame.modifiers(mode,index),survival_carry,bonds):
		return
	_render_battle(index)

func _render_battle(index: int) -> void:
	_screen("battle", ("ONLINE • " if replay_online else "") + Endgame.title(mode,index))
	labels.clear()
	bars.clear()
	portraits.clear()
	reward_text = ""
	turn_ribbon = TurnRibbon.new()
	body.add_child(turn_ribbon)
	battle_arena = ArenaStage.new()
	battle_arena.custom_minimum_size.y = 292
	battle_arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(battle_arena)
	stage_slots.clear()
	stage_slots.resize(8)
	unit_huds.clear()
	unit_huds.resize(8)
	labels.resize(8)
	bars.resize(8)
	portraits.resize(8)
	fx_slots.clear()
	fx_slots.resize(8)
	energy_bars.clear()
	energy_bars.resize(8)
	sprite_motion.clear()
	sprite_motion.resize(8)
	previous_hp.clear()
	previous_shield.clear()
	for u in battle.units:
		previous_hp.append(int(u["hp"]))
		previous_shield.append(int(u["shield"]))
	for id in [2,0,6,4,3,1,7,5]:
		var slot_rect: Rect2 = ArenaStage.slot_rect(id)
		var card := VBoxContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_constant_override("separation",1)
		battle_arena.add_child(card)
		card.anchor_left = slot_rect.position.x
		card.anchor_top = slot_rect.position.y
		card.anchor_right = slot_rect.end.x
		card.anchor_bottom = slot_rect.end.y
		card.offset_left = 0
		card.offset_top = 0
		card.offset_right = 0
		card.offset_bottom = 0
		stage_slots[id] = card
		var holder := Control.new()
		holder.custom_minimum_size.y = 62
		holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(holder)
		var picture := TextureRect.new()
		picture.texture = Art.texture(battle.units[id]["id"])
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.flip_h = id >= 4
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var material := ShaderMaterial.new()
		material.shader = BreatheShader
		picture.material = material
		holder.add_child(picture)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		portraits[id] = picture
		if battle.units[id]["id"] == "astra" and AstraRig.available():
			picture.texture = null
			var rig := AstraRig.new()
			rig.name = "AstraRig"
			picture.add_child(rig)
			rig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		elif HeroCutoutRig.available(str(battle.units[id]["id"])):
			picture.texture = null
			var cutout := HeroCutoutRig.new()
			cutout.hero_id = str(battle.units[id]["id"])
			cutout.name = "HeroCutoutRig"
			picture.add_child(cutout)
			cutout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		elif JointPilot.available(str(battle.units[id]["id"])):
			picture.texture = null
			var joint := JointPilot.new()
			joint.hero_id = str(battle.units[id]["id"])
			joint.name = "JointPilot"
			picture.add_child(joint)
			joint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var accessory := ConstellationRig.new()
		accessory.name = "ConstellationRig"
		accessory.tint = Color("#F4C66B") if battle.units[id]["faction"] == "Solar" else Color("#B39AF3")
		accessory.role = str(battle.units[id]["role"])
		picture.add_child(accessory)
		accessory.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var visual := CombatFX.new()
		holder.add_child(visual)
		visual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fx_slots[id] = visual
		var hud := PanelContainer.new()
		hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := _style(Color("#0B1020CE"),Color("#F4C66B88") if id<4 else Color("#B39AF388"),4)
		style.content_margin_left = 5
		style.content_margin_right = 5
		style.content_margin_top = 2
		style.content_margin_bottom = 2
		hud.add_theme_stylebox_override("panel",style)
		card.add_child(hud)
		hud.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		unit_huds[id] = hud
		var info := VBoxContainer.new()
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_theme_constant_override("separation",1)
		hud.add_child(info)
		var label := _label(info,"",11)
		label.add_theme_constant_override("line_spacing",0)
		label.add_theme_font_size_override("font_size",10)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.clip_text = true
		labels[id] = label
		var bar := ProgressBar.new()
		bar.show_percentage = false
		_thin_bar(bar,Color("#F2CB71") if str(battle.units[id]["id"]).begins_with("boss_") else (Color("#52D4A5") if id < 4 else Color("#D96C82")),5)
		info.add_child(bar)
		bars[id] = bar
		var energy := ProgressBar.new()
		energy.show_percentage = false
		energy.max_value = 2
		_thin_bar(energy,Color("#74B7FF"),3)
		info.add_child(energy)
		energy_bars[id] = energy
	battle_log = RichTextLabel.new()
	battle_log.custom_minimum_size = Vector2(310,30)
	battle_log.scroll_active = false
	battle_log.fit_content = false
	var log_panel := PanelContainer.new()
	log_panel.add_theme_stylebox_override("panel",_style(Color("#0B1020F5"),Color("#43536C"),6))
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation",4)
	body.add_child(controls)
	log_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(log_panel)
	log_panel.add_child(battle_log)
	pause_btn = _button(controls, "Pausar", _pause)
	pause_btn.custom_minimum_size.x = 86
	speed_btn = _button(controls, "1x", _speed)
	speed_btn.custom_minimum_size.x = 48
	_button(controls, "Movimento", _toggle_motion).custom_minimum_size.x = 94
	next_wave_btn = _button(controls,"Próxima onda",_next_wave)
	next_wave_btn.hide()
	_button(controls, "Sair", _leave_battle)
	speed = 1
	running = true
	timer.wait_time = 0.65
	idle_phase = 0.0
	last_visual_round = 1
	_refresh()
	if battle_stage % 4 == 0:
		if not reduce_motion:
			_show_boss_intro(battle.units[4])
		_cue("boss_intro")
	timer.start()

func _tick() -> void:
	if replay_online:
		_replay_tick()
		return
	if not running or not battle.step():
		return
	_refresh()
	if battle.actor() < 0:
		timer.stop()
		running = false
		pause_btn.disabled = true
		var won: bool = battle.outcome == "Vitória"
		var index: int = battle_stage if mode == "campaign" else challenge_index
		reward_text = profile.reward(battle_stage,won) if mode == "campaign" else profile.reward_endgame(mode,index,won)
		profile.record_battle(battle_stage,battle.outcome,battle.history.size(),mode,index)
		if won:
			profile.gain_affinity(profile.team)
		if mode == "campaign":
			selected_stage = profile.stage
		if mode == "survival" and won and challenge_index < Endgame.WAVES:
			survival_carry.clear()
			for i in range(4):
				survival_carry.append(int(battle.units[i]["hp"]))
			next_wave_btn.show()
		note.text = battle.outcome + " | " + reward_text
		_cue("victory" if battle.outcome == "Vitória" else "defeat")
		_persist()
		_show_result()

func _pause() -> void:
	running = not running
	pause_btn.text = "Pausar" if running else "Continuar"
	if running:
		timer.start()
	else:
		timer.stop()
		_reset_motion()

func _speed() -> void:
	speed = 1 if speed == 4 else speed * 2
	speed_btn.text = "%dx" % speed
	_reset_motion()
	timer.wait_time = 0.65 / speed
	if running:
		timer.start()

func _refresh() -> void:
	var active: int = battle.actor()
	if is_instance_valid(turn_ribbon):
		turn_ribbon.update_turns(battle.units,battle.order,battle.cursor,active)
	var last: String = "" if battle.history.is_empty() else battle.history[-1]
	var is_ultimate: bool = last.contains("ULTIMATE")
	var is_critical: bool = last.contains("CRÍTICO")
	var has_heal: bool = false
	var has_shield: bool = false
	var has_damage: bool = false
	if battle.round_number != last_visual_round:
		last_visual_round = battle.round_number
		note.text = "Rodada %d • Nova sequência de turnos" % last_visual_round
	title_label.text = ("ONLINE | " if replay_online else "ASTRAL | ") + (battle.outcome if active < 0 else "%s • Rodada %d" % [Endgame.title(mode,battle_stage if mode == "campaign" else challenge_index),battle.round_number])
	for i in range(labels.size()):
		var u: Dictionary = battle.units[i]
		var hp: int = int(u["hp"])
		var shield: int = int(u["shield"])
		var delta: int = hp - previous_hp[i]
		var shield_delta: int = shield - previous_shield[i]
		var status: String = (" FOGO" if u["burn"] > 0 else "") + (" DEF↓" if u["exposed"] > 0 else "") + (" ATK↓" if u["weakened"] > 0 else "") + (" REGEN" if u["regen"] > 0 else "")
		labels[i].text = "%s%s • Nv.%d\n%d/%d HP%s%s" % ["▶ " if active == i else "",str(u["name"]).trim_prefix("Chefe: "),u["level"],hp,u["max_hp"]," +%d ESC" % shield if shield > 0 else "",status]
		labels[i].tooltip_text = "Energia %d/2 | Escudo %d%s" % [u["energy"],shield,status]
		labels[i].modulate = Color("#738094") if hp == 0 else (Color("#FFE2A1") if active == i else Color.WHITE)
		portraits[i].modulate = Color("#586372") if hp == 0 else Color.WHITE
		if hp == 0:
			(portraits[i].material as ShaderMaterial).set_shader_parameter("motion",0.0)
			var rig = portraits[i].get_node_or_null("AstraRig")
			if rig != null:
				rig.rest()
			var cutout = portraits[i].get_node_or_null("HeroCutoutRig")
			if cutout != null:
				cutout.rest()
			var joint = portraits[i].get_node_or_null("JointPilot")
			if joint != null:
				joint.rest()
		bars[i].max_value = u["max_hp"]
		bars[i].value = hp
		energy_bars[i].value = u["energy"]
		fx_slots[i].state(i == active,shield > 0,hp > 0)
		if delta != 0:
			has_heal = has_heal or delta > 0
			has_damage = has_damage or delta < 0
			if not reduce_motion:
				if delta > 0:
					fx_slots[i].play("heal",Color("#52D4A5"),0.32/speed)
				else:
					fx_slots[i].play("critical" if is_critical else ("burn" if last.contains("queimadura") else "hit"),Color("#F2CB71") if is_critical else Color("#F18A55"),0.32/speed)
		if shield_delta != 0:
			has_shield = true
			if not reduce_motion and delta == 0:
				fx_slots[i].play("shield",Color("#A6C8F5"),0.32/speed)
		if not reduce_motion and (delta != 0 or shield_delta != 0):
			fx_slots[i].show_delta(delta,shield_delta,is_critical,0.40/speed)
		if not reduce_motion and (delta < 0 or shield_delta != 0):
			if previous_hp[i] > 0 and hp == 0:
				_animate_reaction(i,"defeat")
			elif hp > 0:
				_animate_reaction(i,"defend" if shield_delta != 0 else "hit")
		previous_hp[i] = hp
		previous_shield[i] = shield
	if last.is_empty():
		battle_log.text = "A batalha acontece automaticamente."
		return
	battle_log.text = last
	battle_log.modulate = Color("#FFE2A1") if is_ultimate else (Color("#F2CB71") if is_critical else Color.WHITE)
	if battle.last_actor < 0:
		return
	var actor_unit: Dictionary = battle.units[battle.last_actor]
	if not reduce_motion and int(actor_unit["hp"]) > 0:
		_animate_actor(battle.last_actor,has_damage and not is_ultimate,is_ultimate)
		if speed == 1 and not low_power:
			_camera_focus(battle.last_actor,is_ultimate,is_critical)
	if is_ultimate:
		var tint: Color = Color("#F4C66B") if actor_unit["faction"] == "Solar" else Color("#B39AF3")
		if not reduce_motion:
			fx_slots[battle.last_actor].play("ultimate",tint,0.42/speed)
		_cue(_ultimate_cue(actor_unit))
		if not reduce_motion and not low_power and speed == 1 and active >= 0:
			_show_ultimate(actor_unit)
	elif is_critical:
		_cue("critical")
	elif last.contains("queimadura"):
		_cue("burn")
	elif has_heal:
		_cue("heal")
	elif has_shield and not has_damage:
		_cue("shield")
	else:
		_cue(_role_cue(str(actor_unit["role"])))

func _ultimate_cue(unit: Dictionary) -> String:
	for hero in Roster.HEROES:
		if hero[0] == unit["id"]:
			return "ultimate_" + str(unit["id"])
	return "ultimate_solar" if unit["faction"] == "Solar" else "ultimate_lunar"

func _role_cue(role: String) -> String:
	match role:
		"Assassino": return "dash"
		"Mago": return "cast"
		"Guardião": return "guard"
		"Suporte": return "support"
		_: return "hit"

func _process(delta: float) -> void:
	if page == "diagnostics" and is_instance_valid(diagnostics_label):
		diagnostics_elapsed += delta
		if diagnostics_elapsed >= 1.0:
			diagnostics_elapsed = 0.0
			_refresh_diagnostics()
	if page != "battle" or not running or reduce_motion or speed > 2:
		return
	idle_phase += delta
	idle_accumulator += delta
	if idle_accumulator < (0.067 if low_power else 0.033):
		return
	idle_accumulator = 0.0
	for i in range(portraits.size()):
		var p: TextureRect = portraits[i]
		if not is_instance_valid(p) or battle.units[i]["hp"] <= 0:
			continue
		var material := p.material as ShaderMaterial
		material.set_shader_parameter("phase",idle_phase*2.4+float(i)*0.8)
		var rig = p.get_node_or_null("AstraRig")
		var cutout = p.get_node_or_null("HeroCutoutRig")
		var attacking: bool = sprite_motion[i] != null and sprite_motion[i].is_running()
		var joint = p.get_node_or_null("JointPilot")
		var hero: String = str(battle.units[i]["id"])
		var idle: Vector3 = CharacterMotion.idle(hero,idle_phase,i)
		material.set_shader_parameter("motion",0.0 if rig != null or cutout != null or joint != null else 0.012)
		if joint != null:
			joint.pose(1.0 if attacking else 0.35*sin(idle_phase*2.0))
		if rig != null:
			rig.pose(1.5*sin(idle_phase*2.8),2.0 if attacking else 0.6*sin(idle_phase*2.0))
		if cutout != null:
			cutout.pose(1.0*sin(idle_phase*2.6),1.3 if attacking else 0.4*sin(idle_phase*2.0))
		var accessory = p.get_node_or_null("ConstellationRig")
		if accessory != null:
			accessory.pose(idle_phase+float(i)*0.7,attacking)
		if attacking:
			continue
		p.pivot_offset = p.size * Vector2(0.5,0.88)
		p.scale = Vector2(idle.x,idle.y)
		p.position = Vector2(0.0,idle.z)

func _animate_actor(id: int, lunge: bool, ultimate: bool = false) -> void:
	if reduce_motion:
		return
	var picture: TextureRect = portraits[id]
	var prior: Tween = sprite_motion[id]
	if prior != null and prior.is_valid():
		prior.kill()
	picture.position = Vector2.ZERO
	picture.scale = Vector2.ONE
	picture.rotation_degrees = 0.0
	picture.pivot_offset = picture.size * 0.5
	var tween := picture.create_tween()
	sprite_motion[id] = tween
	var direction: float = 1.0 if battle.units[id]["team"] == 0 else -1.0
	var role: String = str(battle.units[id]["role"])
	var motion: Array = CombatDirection.for_role(role)
	var character: Array = CharacterMotion.for_id(str(battle.units[id]["id"]))
	var distance: float = float(motion[0])*float(character[3]) if lunge else 0.0
	var lift: float = float(motion[1])
	var zoom: Vector2 = motion[2]
	if ultimate:
		zoom *= 1.06
	var anticipation: float = 0.045/speed
	var impact: float = 0.085/speed
	var recovery: float = CharacterMotion.action_duration(speed)-anticipation-impact
	var tint: Color = Color("#F4C66B") if battle.units[id]["faction"] == "Solar" else Color("#B39AF3")
	fx_slots[id].strike(str(motion[4]),direction,tint,0.30/speed)
	tween.set_parallel(true)
	tween.tween_property(picture,"position",Vector2(-direction*5.0,0),anticipation)
	tween.tween_property(picture,"rotation_degrees",-direction*float(character[4]),anticipation)
	tween.chain().set_parallel(true)
	tween.tween_property(picture,"position",Vector2(direction*distance,lift),impact).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(picture,"scale",zoom,impact)
	tween.tween_property(picture,"rotation_degrees",direction*float(motion[3]) if lunge else 0.0,impact)
	tween.chain().set_parallel(true)
	tween.tween_property(picture,"position",Vector2.ZERO,recovery)
	tween.tween_property(picture,"scale",Vector2.ONE,recovery)
	tween.tween_property(picture,"rotation_degrees",0.0,recovery)

func _animate_reaction(id: int,kind: String) -> void:
	if reduce_motion or id < 0 or id >= portraits.size():
		return
	var picture: TextureRect = portraits[id]
	var prior: Tween = sprite_motion[id]
	if prior != null and prior.is_valid():
		prior.kill()
	picture.position = Vector2.ZERO
	picture.scale = Vector2.ONE
	picture.rotation_degrees = 0.0
	picture.pivot_offset = picture.size*Vector2(0.5,0.88)
	var direction: float = -1.0 if id < 4 else 1.0
	var tween := picture.create_tween()
	sprite_motion[id] = tween
	tween.set_parallel(true)
	if kind == "defeat":
		tween.tween_property(picture,"position",Vector2(direction*4.0,8.0),0.24/speed)
		tween.tween_property(picture,"rotation_degrees",direction*9.0,0.24/speed)
		tween.tween_property(picture,"scale",Vector2(0.94,0.90),0.24/speed)
	else:
		tween.tween_property(picture,"position",Vector2(direction*(3.0 if kind == "defend" else 8.0),0),0.065/speed)
		tween.tween_property(picture,"scale",Vector2(0.97,1.02) if kind == "defend" else Vector2(1.05,0.96),0.065/speed)
		tween.chain().set_parallel(true)
		tween.tween_property(picture,"position",Vector2.ZERO,0.12/speed)
		tween.tween_property(picture,"scale",Vector2.ONE,0.12/speed)

func _camera_focus(id: int,ultimate: bool,critical: bool) -> void:
	if reduce_motion or low_power or speed != 1 or not is_instance_valid(backdrop) or id < 0 or id >= 8:
		return
	_reset_camera()
	var focus: Rect2 = ArenaStage.slot_rect(id)
	backdrop.pivot_offset = backdrop.size * (focus.position+focus.size*0.5)
	var zoom: float = CombatDirection.camera_zoom(ultimate,critical)
	camera_tween = backdrop.create_tween()
	camera_tween.tween_property(backdrop,"scale",Vector2(zoom,zoom),0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	camera_tween.tween_property(backdrop,"scale",Vector2.ONE,0.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _reset_camera() -> void:
	if camera_tween != null and camera_tween.is_valid():
		camera_tween.kill()
	camera_tween = null
	if is_instance_valid(backdrop):
		backdrop.scale = Vector2.ONE
		backdrop.pivot_offset = Vector2.ZERO

func _reset_motion() -> void:
	_reset_camera()
	for i in range(fx_slots.size()):
		if is_instance_valid(fx_slots[i]):
			fx_slots[i].clear()
		if i < sprite_motion.size():
			var motion: Tween = sprite_motion[i]
			if motion != null and motion.is_valid():
				motion.kill()
			sprite_motion[i] = null
		if i < portraits.size() and is_instance_valid(portraits[i]):
			portraits[i].position = Vector2.ZERO
			portraits[i].scale = Vector2.ONE
			portraits[i].rotation_degrees = 0.0
			var material := portraits[i].material as ShaderMaterial
			if material != null:
				material.set_shader_parameter("motion",0.0)
			var rig = portraits[i].get_node_or_null("AstraRig")
			if rig != null:
				rig.rest()
			var cutout = portraits[i].get_node_or_null("HeroCutoutRig")
			if cutout != null:
				cutout.rest()
			var joint = portraits[i].get_node_or_null("JointPilot")
			if joint != null:
				joint.rest()
			var accessory = portraits[i].get_node_or_null("ConstellationRig")
			if accessory != null:
				accessory.rest()
			for child in portraits[i].get_children():
				if child is Label:
					child.queue_free()
	_clear_cutin()

func _rarity_color(rarity: String) -> Color:
	return Color("#F2CB71") if rarity == "SSR" else (Color("#B58CEB") if rarity == "SR" else Color("#809CBF"))

func _interaction() -> void:
	if not muted and sound != null:
		sound.unlock()
		sound.cue("click")

func _toggle_music() -> void:
	if sound != null:
		sound.toggle_music()
		music_button.text = "Música" if sound.music_enabled else "Música off"
		_save_settings()

func _toggle_audio() -> void:
	if sound != null:
		sound.toggle_effects()
		effects_button.text = "Efeitos" if sound.effects_enabled else "Efeitos off"
		_save_settings()

func _toggle_motion() -> void:
	reduce_motion = not reduce_motion
	if reduce_motion:
		_reset_motion()
	note.text = "Movimento reduzido" if reduce_motion else "Movimento normal"
	_save_settings()

func _cue(key: String) -> void:
	if not muted and sound != null:
		sound.cue(key)

func _clear_cutin() -> void:
	if is_instance_valid(cutin):
		remove_child(cutin)
		cutin.queue_free()
	cutin = null
	if is_instance_valid(cinematic_layer):
		remove_child(cinematic_layer)
		cinematic_layer.queue_free()
	cinematic_layer = null

func _show_ultimate(unit: Dictionary) -> void:
	_show_cinematic(unit,"ULTIMATE",str(unit["ultimate"]),0.54)

func _show_boss_intro(unit: Dictionary) -> void:
	_camera_focus(4,true,false)
	_show_cinematic(unit,"DESAFIO DE CHEFE","PROVAÇÃO • "+str(Art.LOCATIONS[Art.location(battle_stage)]),0.60)

func _show_cinematic(unit: Dictionary, eyebrow: String, detail: String, duration: float) -> void:
	_clear_cutin()
	var tint: Color = Color("#F4C66B") if unit["faction"] == "Solar" else Color("#B39AF3")
	cinematic_layer = CinematicFX.new()
	var signature: Array = UltimateStyle.for_id(str(unit["id"]))
	cinematic_layer.tint = Color(signature[1])
	cinematic_layer.mode = str(signature[0])
	cinematic_layer.boss_intro = eyebrow == "DESAFIO DE CHEFE"
	cinematic_layer.particle_count = int(signature[2])
	cinematic_layer.spin = float(signature[3])
	cinematic_layer.sigil_points = int(CharacterMotion.for_id(str(unit["id"]))[5])
	cinematic_layer.duration = duration
	add_child(cinematic_layer)
	cinematic_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cutin = PanelContainer.new()
	cutin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cutin)
	cutin.position = Vector2(size.x*0.045,size.y*0.23)
	cutin.size = Vector2(size.x*0.91,224)
	cutin.add_theme_stylebox_override("panel",_style(Color("#0B1020E8"),tint,10))
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation",18)
	cutin.add_child(line)
	var p := _portrait(line,unit["id"],214)
	p.texture = Art.splash(str(unit["id"]))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(col)
	var l := _label(col,eyebrow,16)
	l.modulate = tint
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hero := _label(col,str(unit["name"]).trim_prefix("Chefe: "),32)
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skill := _label(col,detail,23)
	skill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skill.modulate = tint
	skill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.modulate.a = 0.60
	p.pivot_offset = Vector2(107,107)
	p.scale = Vector2(0.94,0.94)
	var art_tween := p.create_tween().set_parallel(true)
	art_tween.tween_property(p,"modulate:a",1.0,0.12)
	art_tween.tween_property(p,"scale",Vector2.ONE,0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var node := cutin
	var tween := node.create_tween()
	tween.tween_property(node,"position:x",size.x*0.065,0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_interval(duration-0.24)
	tween.tween_property(node,"modulate:a",0.0,0.14)
	tween.tween_callback(func() -> void:
		if is_instance_valid(node) and cutin == node:
			_clear_cutin())

func _show_result() -> void:
	_clear_cutin()
	_reset_camera()
	# Let the final visual reaction finish without advancing combat.
	if reduce_motion:
		_reset_motion()
	note.text = battle.outcome.to_upper() + "  •  " + reward_text
	if not replay_online and battle.outcome == "Derrota":
		battle_log.text = "Tente reforçar a equipe ou ajustar a formação. Não há custo para tentar novamente."

func _settings() -> void:
	_screen("settings","Ajustes")
	var panel := _panel(body)
	_label(panel,"Áudio e acessibilidade",22)
	var toggles := HBoxContainer.new()
	panel.add_child(toggles)
	var music_toggle := CheckButton.new()
	music_toggle.text = "Música"
	music_toggle.button_pressed = sound.music_enabled
	toggles.add_child(music_toggle)
	music_toggle.toggled.connect(func(_enabled: bool): _toggle_music())
	var effects_toggle := CheckButton.new()
	effects_toggle.text = "Efeitos"
	effects_toggle.button_pressed = sound.effects_enabled
	toggles.add_child(effects_toggle)
	effects_toggle.toggled.connect(func(_enabled: bool): _toggle_audio())
	_label(panel,"Volume da música",16)
	var m := HSlider.new()
	m.min_value = 0
	m.max_value = 100
	m.value = sound.music_level * 100
	panel.add_child(m)
	m.value_changed.connect(_music_volume)
	_label(panel,"Volume dos efeitos",16)
	var e := HSlider.new()
	e.min_value = 0
	e.max_value = 100
	e.value = sound.effects_level * 100
	panel.add_child(e)
	e.value_changed.connect(_effects_volume)
	var check := CheckButton.new()
	check.text = "Reduzir movimento e efeitos animados"
	check.button_pressed = reduce_motion
	check.toggled.connect(_set_motion)
	panel.add_child(check)
	var actions := HBoxContainer.new()
	panel.add_child(actions)
	_button(actions,"Desempenho",_diagnostics_page)
	_button(actions,"Online experimental",_live_page)
	_button(actions,"Backup portátil",_backup_page)
	_button(actions,"Voltar",_home)

func _live_page() -> void:
	if live_busy:
		return
	_screen("live","Online experimental")
	var panel := _panel(body)
	var warning := _label(panel,"Laboratório opcional: perfil remoto separado do offline. Sem importação de saves. Sessão anônima de teste; guarde a chave em local seguro se desejar retornar.",14)
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	live_url = LineEdit.new()
	live_url.placeholder_text = "https://servidor ou http://127.0.0.1:8787"
	live_url.text = live.endpoint
	panel.add_child(live_url)
	live_token = LineEdit.new()
	live_token.secret = true
	live_token.placeholder_text = "Chave da sessão (opcional)"
	live_token.text = live.token
	panel.add_child(live_token)
	var actions := HBoxContainer.new()
	panel.add_child(actions)
	_button(actions,"Nova sessão",func(): _live_request("create"))
	_button(actions,"Consultar",func(): _live_request("refresh"))
	_button(actions,"Invocar / repetir",func(): _live_request("summon"))
	_button(actions,"Conta",_account_page)
	_button(actions,"Jogar online",_enter_cloud)
	_button(actions,"Copiar chave",func():
		if not live.token.is_empty() and live.refresh_token.is_empty():
			DisplayServer.clipboard_set(live.token))
	_button(actions,"Offline",_home)
	live_status = _label(panel,"Nenhuma conexão automática.",14)
	live_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live_show("Sessão local do laboratório")

func _live_show(message: String) -> void:
	if page != "live" or not is_instance_valid(live_status):
		return
	var remote: Dictionary = live.snapshot
	live_status.text = message if remote.is_empty() else "%s | Rev. %d | Ouro %d | Cristais %d | Fase %d" % [message,live.revision,int(remote.get("gold",0)),int(remote.get("gems",0)),int(remote.get("stage",1))]

func _live_request(kind: String) -> void:
	if live_busy:
		return
	var endpoint: String = live_url.text.strip_edges().trim_suffix("/")
	var entered: String = live_token.text.strip_edges()
	if not LiveClient.valid_endpoint(endpoint):
		_live_show("Use HTTPS ou HTTP exclusivamente no loopback local.")
		return
	if endpoint != live.endpoint or (kind != "create" and entered != live.token):
		live.clear_session()
		issued_recovery = ""
	live.endpoint = endpoint
	if kind != "create":
		var regex := RegEx.new()
		regex.compile("^[a-f0-9]{64}$")
		if regex.search(entered) == null:
			_live_show("Chave de sessão inválida.")
			return
		live.token = entered
	live_busy = true
	_live_show("Consultando servidor...")
	var data: Dictionary = {}
	match kind:
		"create":
			issued_recovery = ""
			data = await live.create_session()
		"refresh": data = await live.refresh()
		"summon": data = await live.summon()
	live_busy = false
	if page == "live" and is_instance_valid(live_token):
		live_token.text = live.token
		_live_show("Operação concluída" if data.get("ok",false) else "Falha: " + str(data.get("error","unknown")) + (" | repita a mesma operação se necessário" if data.get("uncertain",false) else ""))

func _account_page() -> void:
	if live_busy:
		return
	_screen("account","Conta online")
	account_scroll = ScrollContainer.new()
	account_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	account_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	account_scroll.follow_focus = true
	account_scroll.clip_contents = true
	body.add_child(account_scroll)
	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	account_scroll.add_child(form)
	var panel := _panel(form)
	var warning := _label(panel,"Conta experimental separada do offline. Use uma senha exclusiva de teste. Guarde o código de recuperação fora do jogo.",14)
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	live_url = LineEdit.new()
	live_url.placeholder_text = "HTTPS ou loopback local"
	live_url.text = live.endpoint
	panel.add_child(live_url)
	account_name = LineEdit.new()
	account_name.placeholder_text = "Usuário: 3–32 letras ASCII, números ou _"
	account_name.text = live.username
	panel.add_child(account_name)
	account_password = LineEdit.new()
	account_password.secret = true
	account_password.placeholder_text = "Senha (mínimo 12 caracteres; nova na recuperação)"
	panel.add_child(account_password)
	account_recovery = LineEdit.new()
	account_recovery.secret = true
	account_recovery.placeholder_text = "Código de recuperação (somente para recuperar)"
	panel.add_child(account_recovery)
	account_invite = LineEdit.new()
	account_invite.secret = true
	account_invite.placeholder_text = "Convite beta (somente cadastro)"
	panel.add_child(account_invite)
	account_notice = CheckBox.new()
	account_notice.text = "Li o aviso de privacidade da beta"
	panel.add_child(account_notice)
	var notice := _label(panel,"Beta fechada: conta, progresso, feedback e solicitações de privacidade ficam no servidor. Senhas são protegidas por hash; não envie dados pessoais no feedback. Solicitações de acesso, correção e exclusão são analisadas pelo operador. Não há compras nem publicidade. Não compartilhe convites ou senhas.",13)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := GridContainer.new()
	actions.columns = 2
	panel.add_child(actions)
	_button(actions,"Cadastrar",func(): _account_request("register"))
	_button(actions,"Vincular convidado",func(): _account_request("link"))
	_button(actions,"Entrar",func(): _account_request("login"))
	_button(actions,"Recuperar",func(): _account_request("recover"))
	var secondary := GridContainer.new()
	secondary.columns = 2
	panel.add_child(secondary)
	_button(secondary,"Renovar sessão",func(): _account_request("renew"))
	_button(secondary,"Novo código",func(): _account_request("recovery-code"))
	_button(secondary,"Copiar código",func():
		if not issued_recovery.is_empty():
			DisplayServer.clipboard_set(issued_recovery)
			account_status.text = "Código copiado, se permitido. Guarde-o com segurança.")
	_button(secondary,"Sair",func(): _account_request("logout"))
	_button(secondary,"Jogar online",_enter_cloud)
	_button(secondary,"Voltar",_live_page)
	var beta_panel := _panel(form)
	_label(beta_panel,"Beta fechada | Feedback e privacidade",17)
	_button(beta_panel,"Consultar beta",func(): _account_request("beta-status"))
	account_feedback_category = OptionButton.new()
	for option in ["Bug","Desempenho","Balanceamento","Acessibilidade","Outro"]:
		account_feedback_category.add_item(option)
	beta_panel.add_child(account_feedback_category)
	account_feedback_rating = OptionButton.new()
	for rating in range(1,6):
		account_feedback_rating.add_item(str(rating))
	account_feedback_rating.select(2)
	beta_panel.add_child(account_feedback_rating)
	_button(beta_panel,"Enviar avaliação (1 a 5)",func(): _account_request("beta-feedback"))
	account_privacy_kind = OptionButton.new()
	for option in ["Acesso aos dados","Correção","Exclusão"]:
		account_privacy_kind.add_item(option)
	beta_panel.add_child(account_privacy_kind)
	_button(beta_panel,"Solicitar análise de privacidade",func(): _account_request("beta-privacy"))
	account_status = _label(body,"Conta: " + (live.username if not live.username.is_empty() else "não autenticada"),14)
	account_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for control in [live_url,account_name,account_password,account_recovery,account_invite,account_notice,account_feedback_category,account_feedback_rating,account_privacy_kind]:
		control.custom_minimum_size.y = PremiumUI.TOUCH_HEIGHT

func _account_request(kind: String) -> void:
	if live_busy:
		return
	var endpoint: String = live_url.text.strip_edges().trim_suffix("/")
	if not LiveClient.valid_endpoint(endpoint):
		account_status.text = "Endereço inválido."
		return
	if endpoint != live.endpoint:
		live.clear_session()
		issued_recovery = ""
	live.endpoint = endpoint
	var name: String = account_name.text
	var password: String = account_password.text
	var code: String = account_recovery.text
	var invite: String = account_invite.text.strip_edges() if kind == "register" else ""
	var notice_version: int = 1 if account_notice.button_pressed else 0
	account_invite.clear()
	account_password.clear()
	account_recovery.clear()
	live_busy = true
	account_status.text = "Consultando servidor..."
	var data: Dictionary = {}
	match kind:
		"renew": data = await live.renew()
		"logout": data = await live.sign_out()
		"beta-status": data = await live.beta_status()
		"beta-feedback": data = await live.beta_feedback(["bug","performance","balance","accessibility","other"][account_feedback_category.selected],account_feedback_rating.selected+1)
		"beta-privacy": data = await live.beta_privacy(["access","correction","deletion"][account_privacy_kind.selected])
		_: data = await live.account(kind,name,password,code,invite,notice_version)
	live_busy = false
	if data.get("ok",false):
		if kind in ["register","link","login","recover","logout"]:
			issued_recovery = ""
		if data.has("recovery_code"):
			issued_recovery = str(data["recovery_code"])
	if page == "account" and is_instance_valid(account_status):
		if data.get("ok",false) and kind == "beta-status":
			account_status.text = "Canal: " + str(data.get("channel","")) + " | build mínimo: " + str(data.get("min_build",0)) + (" | manutenção" if data.get("maintenance",false) else " | disponível")
			return
		if data.get("ok",false) and kind == "beta-privacy":
			account_status.text = "Solicitação pendente: " + str(data.get("id",""))
			return
		account_status.text = ("Operação concluída | " + live.username + (" | Copie e guarde o código de recuperação." if data.has("recovery_code") else "")) if data.get("ok",false) else Journey.error_message(str(data.get("error","unknown")))

func _gateway() -> void:
	_screen("gateway","Escolha sua jornada")
	var panel := _panel(body)
	var title := _label(panel,"A S T R A L  •  CRÔNICAS",28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var description := _label(panel,"Duas jornadas independentes. Offline usa seu progresso neste aparelho; online usa exclusivamente o perfil remoto. Nenhum recurso é transferido entre elas.",16)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feature(panel,"astra",PremiumUI.GOLD,90,true)
	_button(panel,"Jogar offline",_offline_entry)
	_button(panel,"Jogar online • conta",_account_page)
	_button(panel,"Sessão de convidado / chave",_live_page)

func _offline_entry() -> void:
	if not profile.tutorial_seen and profile.cleared == 0:
		tutorial_step = 0
		_tutorial()
	else:
		_home()

func _enter_cloud() -> void:
	replay_online = false
	if live_busy:
		return
	if live.token.is_empty():
		_account_page()
		account_status.text = "Autentique-se ou crie uma sessão antes de jogar online."
		return
	var origin_page: String = page
	live_busy = true
	var data: Dictionary = await live.refresh()
	live_busy = false
	if page != origin_page:
		return
	if not data.get("ok",false):
		_account_page()
		account_status.text = "Falha: " + str(data.get("error","unknown"))
		return
	cloud_result = {}
	live_busy = true
	var content: Dictionary = await live.refresh_live()
	social_query = ""
	await live.refresh_social()
	live_busy = false
	if page != origin_page:
		return
	cloud_message = "Perfil sincronizado." if content.get("ok",false) else "Perfil sincronizado; eventos indisponíveis."
	_cloud_page("home")

func _cloud_page(tab: String = "campaign") -> void:
	replay_online = false
	cloud_tab = tab
	_screen("cloud","ONLINE • " + {"home":"Santuário","campaign":"Campanha","heroes":"Heróis","summon":"Invocação","team":"Formação","missions":"Missões","history":"Histórico","endgame":"Desafios","events":"Eventos","social":"Aliança"}.get(tab,"Jornada"))
	var remote: Dictionary = live.snapshot
	if tab == "home":
		_show_lobby(true)
		return
	var controls := HBoxContainer.new()
	body.add_child(controls)
	_button(controls,"Sincronizar",_cloud_refresh).disabled = live_busy
	_button(controls,"Repetir pendência",_cloud_retry).disabled = live_busy or live.pending_key.is_empty() or live.revision < 0
	_button(controls,"Missões",_cloud_page.bind("missions"))
	_button(controls,"Eventos",_cloud_page.bind("events"))
	_button(controls,"Aliança",_cloud_page.bind("social"))
	_button(controls,"Histórico",_cloud_page.bind("history"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var panel := _panel(scroll)
	var status := _label(panel,cloud_message,14)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if remote.is_empty():
		_label(panel,"Sem perfil remoto. Entre na sua conta.",20)
		return
	var heroes: Dictionary = remote.get("heroes",{})
	match tab:
		"campaign":
			var stage: int = clampi(int(remote.get("stage",1)),1,12)
			backdrop.texture = Art.background(stage)
			_label(panel,"Campanha • %d/12 concluídas" % int(remote.get("cleared",0)),22)
			cloud_stage = OptionButton.new()
			panel.add_child(cloud_stage)
			for i in range(1,13):
				cloud_stage.add_item("Fase %02d" % i,i)
				cloud_stage.set_item_disabled(i-1,i>stage)
			cloud_stage.select(stage-1)
			_button(panel,"Batalhar no servidor",_cloud_battle).disabled = _cloud_blocked()
			_label(panel,"O servidor confirma o combate e a recompensa antes de reproduzir os eventos.",14).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if cloud_result.has("history"):
				_label(panel,str(cloud_result.get("outcome","")) + " | " + str(cloud_result.get("reward","")),22)
				if Replay.valid_bundle(cloud_result.get("waves")):
					_button(panel,"Rever combate",_start_cloud_replay)
				var log := _label(panel,"\n".join(PackedStringArray(cloud_result["history"])),14)
				log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		"heroes":
			var ids := heroes.keys()
			ids.sort_custom(func(a,b): return int(a)<int(b))
			for key in ids:
				var id: int = int(key)
				if id < 0 or id >= Roster.HEROES.size():
					continue
				var h: Dictionary = heroes[key]
				var row := HBoxContainer.new()
				panel.add_child(row)
				var pic := TextureRect.new()
				pic.texture = Art.thumbnail(Roster.HEROES[id][0])
				pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				pic.custom_minimum_size = Vector2(64,64)
				row.add_child(pic)
				var label := _label(row,"%s • %s\nNv %d | Equip %d | Rank %d | Fragmentos %d" % [Roster.HEROES[id][1],Roster.RARITY[id],int(h["level"]),int(h["gear"]),int(h["rank"]),int(h["shards"])],14)
				label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				for kind in [["level","Nível"],["gear","Equip."],["rank","Rank"]]:
					_button(row,kind[1],_cloud_action.bind({"op":"upgrade","id":id,"kind":kind[0]})).disabled = _cloud_blocked()
				var relic := OptionButton.new()
				row.add_child(relic)
				relic.add_item("Sem relíquia")
				for i in range(Progression.RELICS.size()):
					relic.add_item(Progression.RELICS[i][0])
					relic.set_item_disabled(i+1,int(remote.get("cleared",0))<int(Progression.RELICS[i][5]))
				relic.select(clampi(int(remote.get("equipped",{}).get(str(id),-1))+1,0,Progression.RELICS.size()))
				relic.disabled = _cloud_blocked()
				relic.item_selected.connect(func(index: int): _cloud_action({"op":"equip","id":id,"relic":index-1}))
		"summon":
			_label(panel,"Portal celestial • 100 cristais",22)
			_feature(panel,"astra",PremiumUI.GOLD,100,true)
			_label(panel,"SSR 5%% • SR 25%% • R 70%% • garantia SSR em até 30 invocações | Pity %d/30" % int(remote.get("pity",0)),14).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_button(panel,"Invocar 1 vez",_cloud_action.bind({"op":"summon"})).disabled = _cloud_blocked() or int(remote.get("gems",0))<100
			_button(panel,"Invocar 10 • 1000 cristais",_cloud_action.bind({"op":"summon_multi"})).disabled = _cloud_blocked() or int(remote.get("gems",0))<1000
			_cloud_banners(panel,remote)
			if cloud_result.has("drops") or cloud_result.has("id"):
				_button(panel,"Rever invocação",_cloud_reveal)
			if cloud_result.has("id"):
				var id: int = int(cloud_result["id"])
				if id >= 0 and id < Roster.HEROES.size():
					_label(panel,"%s • %s%s" % [Roster.HEROES[id][1],str(cloud_result.get("rarity",""))," • fragmento" if cloud_result.get("duplicate",false) else ""],22)
		"team":
			_label(panel,"Quatro heróis distintos • frente e retaguarda",20)
			cloud_picks.clear()
			var team: Array = remote.get("team",[])
			for slot in range(4):
				var pick := OptionButton.new()
				panel.add_child(pick)
				for key in heroes.keys():
					var id: int = int(key)
					if id >= 0 and id < Roster.HEROES.size():
						pick.add_item(Roster.HEROES[id][1],id)
						if slot < team.size() and id == int(team[slot]):
							pick.select(pick.item_count-1)
				cloud_picks.append(pick)
			_button(panel,"Salvar formação online",_cloud_formation).disabled = _cloud_blocked()
		"missions":
			_label(panel,"Missões diárias • UTC do servidor",20)
			var counts: Dictionary = remote.get("daily_counts",{})
			var claimed: Array = remote.get("daily_claimed",[])
			for i in range(Progression.DAILY.size()):
				var mission: Array = Progression.DAILY[i]
				var count: int = int(counts.get(mission[0],0))
				_button(panel,"%s • %d/%d%s" % [mission[1],count,mission[2]," • resgatado" if i in claimed else " • resgatar"],_cloud_action.bind({"op":"claim_daily","index":i,"day":int(remote.get("daily_day",0))})).disabled = _cloud_blocked() or i in claimed or count<int(mission[2])
			_label(panel,"Conquistas",20)
			var awards: Array = remote.get("achievements",[])
			for i in range(Progression.ACHIEVEMENTS.size()):
				var task: Array = Progression.ACHIEVEMENTS[i]
				var progress: int = heroes.size() if i == 3 else int(remote.get("cleared",0))
				_button(panel,"%s • %d/%d%s" % [task[1],progress,task[2]," • resgatado" if i in awards else " • resgatar"],_cloud_action.bind({"op":"claim_achievement","index":i})).disabled = _cloud_blocked() or i in awards or progress<int(task[2])
		"social":
			_cloud_social(panel,remote)
		"events":
			_cloud_events(panel,remote)
		"endgame":
			var cleared: int = int(remote.get("cleared",0))
			var tower: int = int(remote.get("tower_best",0))
			var survival: int = int(remote.get("survival_best",0))
			_label(panel,"Torre • %d/12 andares" % tower,22)
			_button(panel,"Próximo andar %d" % mini(12,tower+1),_cloud_action.bind({"op":"challenge","mode":"tower","index":tower+1})).disabled = _cloud_blocked() or cleared<8 or tower>=12
			_label(panel,"Sobrevivência • recorde %d/5" % survival,20)
			_button(panel,"Iniciar jornada de 5 ondas",_cloud_action.bind({"op":"challenge","mode":"survival","index":1})).disabled = _cloud_blocked() or cleared<12
			for i in range(1,4):
				_button(panel,Endgame.title("boss",i) + (" • prêmio recebido" if i in remote.get("boss_claims",[]) else ""),_cloud_action.bind({"op":"challenge","mode":"boss","index":i})).disabled = _cloud_blocked() or cleared<i*4
			if Replay.valid_bundle(cloud_result.get("waves")):
				_button(panel,"Rever combate",_start_cloud_replay)
		"history":
			_label(panel,"Últimas batalhas remotas",22)
			for record in remote.get("records",[]):
				_label(panel,"%s | %s | %d turnos" % [Endgame.title(str(record.get("mode","campaign")),int(record.get("index",record["stage"])) if str(record.get("mode","campaign"))!="campaign" else int(record["stage"])),str(record["result"]),int(record["turns"])],16)
	note.text = "ONLINE • revisão %d | servidor autoritativo" % live.revision

func _cloud_banners(panel: Container,remote: Dictionary) -> void:
	var catalog: Dictionary = live.live_catalog
	var state: Dictionary = live.live_state
	var version: int = int(catalog.get("version",0))
	for raw in catalog.get("banners",[]):
		if not raw is Dictionary or str(raw.get("id",""))=="standard":
			continue
		var id: int = int(raw.get("featured",-1))
		if id<0 or id>=Roster.HEROES.size() or Roster.RARITY[id]!="SSR":
			continue
		var banner_id: String = str(raw["id"])
		_label(panel,str(raw["label"]) + " • " + str(Roster.HEROES[id][1]),22)
		_feature(panel,Roster.HEROES[id][0],PremiumUI.GOLD,100,true)
		_label(panel,"Até %s UTC | SSR 5%% • SR 25%% • R 70%% | 50%% dos SSR são o destaque (2,5%% por tentativa normal); outros SSR dividem 2,5%%. Garantia SSR em até 30, sem garantia do destaque. Pity %d/30 independente." % [str(raw.get("ends_at","")).replace("T"," ").trim_suffix("Z"),int(state.get("pity",{}).get(banner_id,0))],14).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		for count in [1,10]:
			_button(panel,"Invocar %d • %d cristais" % [count,count*100],_cloud_action.bind({"op":"banner_pull","banner":banner_id,"count":count,"catalog_version":version})).disabled = _cloud_blocked() or int(remote.get("gems",0))<count*100

func _cloud_events(panel: Container,remote: Dictionary) -> void:
	var catalog: Dictionary = live.live_catalog
	var state: Dictionary = live.live_state
	if catalog.is_empty():
		_label(panel,"Catálogo indisponível. Sincronize com o servidor.",18)
		return
	var version: int = int(catalog["version"])
	var day: int = int(catalog["day"])
	var clock: String = Time.get_datetime_string_from_unix_time(int(float(catalog["server_time"])/1000.0))
	_label(panel,"Última consulta ao servidor: " + clock.replace("T"," ") + " UTC",14)
	var reward: Dictionary = catalog.get("login_reward",{})
	var claimed: bool = int(state.get("login_day",-1))>=day
	_label(panel,"Presença diária • reinício 00:00 UTC",22)
	_button(panel,("Resgatado hoje" if claimed else "Resgatar presença") + " | +%d ouro +%d cristais" % [int(reward.get("gold",0)),int(reward.get("gems",0))],_cloud_action.bind({"op":"login_claim","day":day,"catalog_version":version})).disabled = _cloud_blocked() or claimed
	for raw in catalog.get("events",[]):
		if not raw is Dictionary:
			continue
		var id: String = str(raw["id"])
		var progress: Dictionary = state.get("events",{}).get(id,{})
		var target: int = int(raw["target"])
		var count: int = int(progress.get("count",0))
		var done: bool = bool(progress.get("claimed",false))
		var metric: String = str(raw["metric"])
		var event_reward: Dictionary = raw["reward"]
		_label(panel,str(raw["label"]),22)
		var description := _label(panel,"%s • %d/%d | até %s UTC" % [{"wins":"Vitórias","pulls":"Invocações","challenge_wins":"Vitórias no desafio"}.get(metric,metric),count,target,str(raw["ends_at"]).replace("T"," ").trim_suffix("Z")],14)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if metric=="challenge_wins":
			_button(panel,"Desafiar • fase %d" % int(raw["stage"]),_cloud_action.bind({"op":"event_battle","event":id,"catalog_version":version})).disabled = _cloud_blocked() or done or count>=target or int(remote.get("stage",1))<int(raw["stage"])
		_button(panel,("Prêmio recebido" if done else "Resgatar") + " | +%d ouro +%d cristais" % [int(event_reward["gold"]),int(event_reward["gems"])],_cloud_action.bind({"op":"event_claim","event":id,"catalog_version":version})).disabled = _cloud_blocked() or done or count<target
	if Replay.valid_bundle(cloud_result.get("waves")):
		_button(panel,"Rever combate",_start_cloud_replay)

func _social_section(tab: String) -> void:
	social_tab = tab
	_cloud_page("social")

func _social_button(panel: Container,label: String,inputs: Dictionary,disabled: bool = false) -> void:
	_button(panel,label,_cloud_action.bind(inputs)).disabled = _cloud_blocked() or disabled

func _social_text(panel: Container,placeholder: String) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.max_length = 24
	panel.add_child(field)
	return field

func _social_join() -> void:
	if is_instance_valid(social_input):
		_cloud_action({"op":"social_join","nickname":social_input.text.strip_edges()})

func _guild_create() -> void:
	if is_instance_valid(social_input):
		_cloud_action({"op":"guild_create","name":social_input.text.strip_edges()})

func _social_search() -> void:
	if live_busy or not is_instance_valid(social_input) or page!="cloud":
		return
	social_query = social_input.text.strip_edges()
	live_busy = true
	var data: Dictionary = await live.refresh_social(social_query)
	live_busy = false
	cloud_message = "Aliança sincronizada." if data.get("ok",false) else "Falha: "+str(data.get("error","unknown"))
	if page=="cloud":
		_cloud_page(cloud_tab)

func _defense_save() -> void:
	var ids: Array[int] = []
	for pick in defense_picks:
		ids.append(pick.get_selected_id())
	_cloud_action({"op":"defense_set","ids":ids})

func _report_player(id: String,reason: OptionButton) -> void:
	if is_instance_valid(reason):
		_cloud_action({"op":"social_report","target":id,"reason":["nickname","harassment","cheating","other"][reason.selected]})

func _cloud_social(panel: Container,remote: Dictionary) -> void:
	var state: Dictionary = live.social
	if state.is_empty():
		_label(panel,"Aliança indisponível. Sincronize o perfil.",18)
		return
	if not state.get("enabled",false):
		_label(panel,"ALIANÇA • Jornada social",24)
		_label(panel,"Participação opcional. Seu apelido, identificador público, progresso e classificação serão visíveis a outros participantes. O login e as moedas permanecem privados.",15).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if not state.get("registered",false):
			_label(panel,"Vincule uma conta permanente antes de participar.",16)
			_button(panel,"Conta",_account_page)
			return
		social_input = _social_text(panel,"Apelido público (3–24 caracteres)")
		_button(panel,"Publicar perfil",_social_join).disabled = _cloud_blocked()
		return
	var me: Dictionary = state["me"]
	_label(panel,str(me["nickname"])+" • Aliança",22)
	_label(panel,"ID: "+str(me["id"]),12)
	var menu := HBoxContainer.new()
	panel.add_child(menu)
	for entry in [["friends","Amigos"],["guild","Guilda"],["arena","Arena"],["rank","Rankings"],["safety","Segurança"]]:
		var button := _button(menu,entry[1],_social_section.bind(entry[0]))
		if social_tab==entry[0]:
			_accent(button,PremiumUI.GOLD)
	match social_tab:
		"friends":
			_label(panel,"Buscar jogadores",18)
			social_input = _social_text(panel,"Apelido")
			social_input.text = social_query
			_button(panel,"Buscar / atualizar",_social_search).disabled = live_busy
			var known: Dictionary = {}
			for friend in state.get("friends",[]):
				var id: String = str(friend["id"])
				known[id] = true
				var row := HBoxContainer.new()
				panel.add_child(row)
				_label(row,str(friend["nickname"])+" • "+("Amigo" if int(friend["accepted"])==1 else ("Recebida" if friend["direction"]=="incoming" else "Enviada")),15).size_flags_horizontal = Control.SIZE_EXPAND_FILL
				if int(friend["accepted"])==0 and friend["direction"]=="incoming":
					_social_button(row,"Aceitar",{"op":"friend_accept","target":id})
				_social_button(row,"Remover / cancelar",{"op":"friend_remove","target":id})
			for player in state.get("players",[]):
				var id: String = str(player["id"])
				if not known.has(id):
					_social_button(panel,str(player["nickname"])+" • adicionar amigo",{"op":"friend_request","target":id})
			_social_button(panel,"Ocultar perfil e remover amizades",{"op":"social_hide"},state.get("guild")!=null)
		"guild":
			var guild: Variant = state.get("guild")
			if guild==null:
				_label(panel,"Fundar guilda",20)
				social_input = _social_text(panel,"Nome da guilda")
				_button(panel,"Criar",_guild_create).disabled = _cloud_blocked()
				if state.get("application")!=null:
					_social_button(panel,"Cancelar solicitação",{"op":"guild_cancel"})
				for candidate in state.get("guilds",[]):
					_social_button(panel,"%s • %d/30 • %d pontos" % [candidate["name"],int(candidate["members"]),int(candidate["points"])],{"op":"guild_apply","guild":candidate["id"]},state.get("application")!=null or int(candidate["members"])>=30)
			else:
				var membership: Dictionary = state["membership"]
				var role: String = str(membership["role"])
				_label(panel,"%s • %d pontos • %s" % [guild["name"],int(guild["points"]),role],20)
				_label(panel,"Sua contribuição nesta guilda: %d" % int(membership["contributed"]),15)
				_social_button(panel,"Contribuir 100 ouro • uma vez/dia",{"op":"guild_contribute"},int(membership["last_day"])>=int(state["day"]) or int(remote.get("gold",0))<100)
				for player in state.get("members",[]):
					var id: String = str(player["id"])
					var target_role: String = str(player["role"])
					_label(panel,"%s • %s • %d pontos" % [player["nickname"],target_role,int(player["contributed"])],15)
					if id==str(me["id"]) or target_role=="leader":
						continue
					var row := HBoxContainer.new()
					panel.add_child(row)
					if role=="leader":
						_social_button(row,"Promover" if target_role=="member" else "Rebaixar",{"op":"guild_role","target":id,"role":"officer" if target_role=="member" else "member"})
						_social_button(row,"Transferir liderança",{"op":"guild_transfer","target":id})
					if role=="leader" or (role=="officer" and target_role=="member"):
						_social_button(row,"Expulsar",{"op":"guild_kick","target":id})
				for applicant in state.get("applicants",[]):
					var row := HBoxContainer.new()
					panel.add_child(row)
					_label(row,str(applicant["nickname"]),15).size_flags_horizontal = Control.SIZE_EXPAND_FILL
					_social_button(row,"Aceitar",{"op":"guild_accept","target":applicant["id"]})
					_social_button(row,"Recusar",{"op":"guild_reject","target":applicant["id"]})
				_social_button(panel,"Sair da guilda",{"op":"guild_leave"},role=="leader" and state.get("members",[]).size()>1)
		"arena":
			var arena: Dictionary = state["arena"]
			_label(panel,"Arena • temporada "+str(state["season"]),22)
			_feature(panel,"seraphine",PremiumUI.LUNAR,90,true)
			_label(panel,"%d pontos • %d V / %d D / %d E • %d/%d ataques hoje" % [int(arena["rating"]),int(arena["wins"]),int(arena["losses"]),int(arena["draws"]),int(arena["used"]),int(arena["limit"])],16)
			_label(panel,"Defesa publicada é um retrato dos atributos atuais. Republique após evoluir os heróis. Ataque utiliza sua equipe de campanha; sem prêmio em moedas.",14).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var saved: Array = arena.get("defense",[])
			var ids: Array = saved if saved.size()==4 else remote.get("team",[])
			var heroes: Dictionary = remote.get("heroes",{})
			defense_picks.clear()
			for slot in range(4):
				var pick := OptionButton.new()
				panel.add_child(pick)
				for key in heroes:
					var id: int = int(key)
					if id<0 or id>=Roster.HEROES.size():
						continue
					pick.add_item(Roster.HEROES[id][1],id)
					if slot<ids.size() and id==int(ids[slot]):
						pick.select(pick.item_count-1)
				defense_picks.append(pick)
			_button(panel,"Publicar defesa",_defense_save).disabled = _cloud_blocked()
			_social_button(panel,"Encontrar adversário e batalhar",{"op":"arena_match","season":state["season"]},saved.size()!=4 or int(arena["used"])>=int(arena["limit"]))
			if Replay.valid_bundle(cloud_result.get("waves")) and cloud_result.get("mode","")=="arena":
				_button(panel,"Rever última partida",_start_cloud_replay)
			for match_row in arena.get("matches",[]):
				var delta: int = int(match_row["delta"]) * (1 if match_row["side"]=="attack" else -1)
				_label(panel,"%s • %s • %s • %d pontos" % [match_row["opponent"],"Ataque" if match_row["side"]=="attack" else "Defesa",match_row["outcome"],delta],14)
		"safety":
			_label(panel,"Segurança da comunidade",22)
			_label(panel,"Bloqueios removem amizades e impedem novas solicitações e partidas entre os jogadores. Denúncias seguem para revisão humana; não provocam punição automática.",14).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			for blocked in state.get("blocks",[]):
				_social_button(panel,"Desbloquear "+str(blocked["nickname"]),{"op":"social_unblock","target":blocked["id"]})
			var targets: Dictionary = {}
			for group in ["players","friends","members"]:
				for player in state.get(group,[]):
					if str(player["id"])!=str(me["id"]):
						targets[str(player["id"])]=str(player["nickname"])
			for id in targets:
				_label(panel,str(targets[id]),18)
				_social_button(panel,"Bloquear",{"op":"social_block","target":id})
				var reason := OptionButton.new()
				panel.add_child(reason)
				for label in ["Apelido inadequado","Assédio","Trapaça","Outro"]:
					reason.add_item(label)
				_button(panel,"Enviar denúncia",_report_player.bind(id,reason)).disabled = _cloud_blocked()
		"rank":
			_label(panel,"Classificação da arena • "+str(state["season"]),20)
			var position: int = 1
			for player in state.get("rankings",[]):
				_label(panel,"%02d • %s • %d pts" % [position,player["nickname"],int(player["rating"])],15)
				position += 1
			_label(panel,"Progressão • campanha e torre",20)
			position = 1
			for player in state.get("progression",[]):
				_label(panel,"%02d • %s • fase %d • torre %d" % [position,player["nickname"],int(player["cleared"]),int(player["tower"])],15)
				position += 1
			_label(panel,"Guildas • contribuição coletiva",20)
			for guild in state.get("guilds",[]):
				_label(panel,"%s • %d pts" % [guild["name"],int(guild["points"])],15)

func _cloud_blocked() -> bool:
	return live_busy or not live.pending_key.is_empty() or live.revision < 0

func _cloud_battle() -> void:
	if is_instance_valid(cloud_stage):
		_cloud_action({"op":"battle","stage":cloud_stage.get_selected_id()})

func _cloud_formation() -> void:
	var ids: Array[int] = []
	for pick in cloud_picks:
		ids.append(pick.get_selected_id())
	_cloud_action({"op":"formation","ids":ids})

func _cloud_action(inputs: Dictionary) -> void:
	if _cloud_blocked() or page != "cloud":
		return
	live_busy = true
	note.text = "Processando no servidor..."
	var data: Dictionary = await live.action(inputs)
	if data.get("ok",false) and cloud_tab=="social":
		await live.refresh_social(social_query)
	live_busy = false
	_cloud_finish(data)

func _cloud_retry() -> void:
	if live_busy or page != "cloud":
		return
	live_busy = true
	var data: Dictionary = await live.retry_pending()
	if data.get("ok",false) and cloud_tab=="social":
		await live.refresh_social(social_query)
	live_busy = false
	_cloud_finish(data)

func _cloud_refresh() -> void:
	if live_busy or page != "cloud":
		return
	live_busy = true
	var data: Dictionary = await live.refresh()
	if data.get("ok",false):
		var content: Dictionary = await live.refresh_live()
		if not content.get("ok",false):
			live.live_catalog.clear()
		await live.refresh_social(social_query)
	live_busy = false
	cloud_message = "Perfil sincronizado." if data.get("ok",false) else "Falha: " + str(data.get("error","unknown"))
	if page == "cloud":
		_cloud_page(cloud_tab)

func _cloud_finish(data: Dictionary) -> void:
	if data.get("ok",false):
		cloud_result = data.get("result",{})
		cloud_message = "Operação confirmada pelo servidor." + (" | " + str(cloud_result["reward"]) if cloud_result.has("reward") else "")
	else:
		cloud_message = Journey.error_message(str(data.get("error","unknown")))
		if data.get("error","") == "job_pending":
			cloud_message = "Operação na fila do servidor. Consulte a pendência para receber o resultado."
		elif data.get("uncertain",false):
			cloud_message += " | Repita a pendência com a mesma chave."
		elif data.get("error","") == "receipt_compacted":
			cloud_message = "Operação anterior já confirmada. Sincronize o perfil; o replay antigo não está mais disponível."
		elif data.get("error","") in ["revision_conflict","catalog_conflict","season_conflict"]:
			cloud_message += " | Sincronize antes de escolher uma nova ação."
	if page == "cloud":
		_cloud_page(cloud_tab)
		if data.get("ok",false):
			if Replay.valid_bundle(cloud_result.get("waves")):
				_start_cloud_replay()
			elif cloud_result.has("drops") or cloud_result.has("id"):
				_cloud_reveal()

func _start_cloud_replay() -> void:
	var waves: Variant = cloud_result.get("waves")
	if page != "cloud" or live_busy or not Replay.valid_bundle(waves):
		return
	replay_waves = waves.duplicate(true)
	replay_online = true
	replay_wave = 0
	_replay_launch()

func _replay_launch() -> void:
	var wave: Dictionary = replay_waves[replay_wave]
	mode = str(wave["mode"])
	challenge_index = int(wave["index"])
	battle_stage = int(wave["stage"])
	replay_frame = 0
	Replay.apply(battle,wave,0)
	_render_battle(challenge_index)
	note.text = "ONLINE • reprodução de combate confirmado"

func _replay_tick() -> void:
	if not running or replay_wave >= replay_waves.size():
		return
	var wave: Dictionary = replay_waves[replay_wave]
	if replay_frame+1 >= wave["frames"].size():
		return
	replay_frame += 1
	Replay.apply(battle,wave,replay_frame)
	_refresh()
	if replay_frame == wave["frames"].size()-1:
		timer.stop()
		running = false
		pause_btn.disabled = true
		reward_text = str(wave["reward"])
		next_wave_btn.visible = replay_wave+1 < replay_waves.size()
		_cue("victory" if battle.outcome=="Vitória" else "defeat")
		_show_result()
		note.text += " | registrado no servidor"

func _cloud_reveal() -> void:
	if page != "cloud" or live_busy or is_instance_valid(reveal):
		return
	var drops: Variant = cloud_result.get("drops",[cloud_result] if cloud_result.has("id") else [])
	if not drops is Array or drops.size() not in [1,10]:
		return
	var ids: Array[int] = []
	var lines: Array[String] = []
	var best: int = -1
	var priority: Dictionary = {"R":0,"SR":1,"SSR":2}
	for drop in drops:
		if not drop is Dictionary or not Replay.integer(drop.get("id"),0,Roster.HEROES.size()-1):
			return
		var id: int = int(drop["id"])
		var rarity: String = str(drop.get("rarity",""))
		if rarity != Roster.RARITY[id]:
			return
		ids.append(id)
		lines.append("%s %s%s" % [Roster.HEROES[id][1],rarity," (+1 frag.)" if drop.get("duplicate",false) else " (novo)"])
		if best<0 or priority[rarity]>priority[Roster.RARITY[best]]:
			best = id
	last_reveal_ids.assign(ids)
	_show_reveal(best,lines)
	_cue("summon_" + Roster.RARITY[best].to_lower())

func _diagnostics_page() -> void:
	_screen("diagnostics","Desempenho")
	var panel := _panel(body)
	_label(panel,"Qualidade gráfica",22)
	var options := OptionButton.new()
	options.add_item("Normal • até 60 FPS")
	options.add_item("Econômico • até 30 FPS")
	options.select(1 if low_power else 0)
	panel.add_child(options)
	options.item_selected.connect(_set_quality)
	var explanation := _label(panel,"Econômico reduz a frequência das animações de repouso e desativa o zoom de câmera. O combate e as recompensas não mudam.",14)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	diagnostics_label = _label(panel,"",16)
	diagnostics_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	diagnostics_elapsed = 0.0
	_refresh_diagnostics()
	var disclaimer := _label(panel,"Dados locais do motor; memória estática não representa a RAM total do processo. FPS nesta tela não mede o desempenho de combate.",14)
	disclaimer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := HBoxContainer.new()
	panel.add_child(actions)
	_button(actions,"Copiar diagnóstico",_copy_diagnostics)
	_button(actions,"Voltar",_settings)

func _diagnostics_text() -> String:
	var version: String = str(ProjectSettings.get_setting("application/config/version",""))
	var memory: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	var memory_text: String = "%.1f MiB" % (memory / 1048576.0) if memory > 0.0 else "indisponível"
	return "Astral %s | %s | %s\nFPS: %.0f | Memória estática: %s\nInicialização da interface: %d ms | Janela: %s\nPerfil gráfico: %s" % [version,OS.get_name(),RenderingServer.get_current_rendering_method(),Performance.get_monitor(Performance.TIME_FPS),memory_text,startup_ui_ms,str(get_viewport().get_visible_rect().size),"Econômico" if low_power else "Normal"]

func _refresh_diagnostics() -> void:
	if is_instance_valid(diagnostics_label):
		diagnostics_label.text = _diagnostics_text()

func _copy_diagnostics() -> void:
	DisplayServer.clipboard_set(_diagnostics_text())
	note.text = "Diagnóstico enviado à área de transferência, se permitido."

func _set_quality(index: int) -> void:
	if index < 0 or index > 1:
		return
	low_power = index == 1
	if is_instance_valid(lobby):
		lobby.set_animated(not reduce_motion and not low_power)
	Engine.max_fps = 30 if low_power else 60
	_reset_camera()
	_save_settings()
	_refresh_diagnostics()

func _set_motion(value: bool) -> void:
	reduce_motion = value
	if is_instance_valid(lobby):
		lobby.set_animated(not reduce_motion and not low_power)
	if reduce_motion:
		_reset_motion()
		_skip_reveal()
		if page_transition != null and page_transition.is_valid():
			page_transition.kill()
		body.modulate.a = 1.0
	_save_settings()

func _music_volume(value: float) -> void:
	sound.set_levels(value/100.0,sound.effects_level)
	_save_settings()

func _effects_volume(value: float) -> void:
	sound.set_levels(sound.music_level,value/100.0)
	_save_settings()

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path + ".settings") == OK:
		reduce_motion = bool(cfg.get_value("settings","reduce_motion",false))
		low_power = bool(cfg.get_value("settings","low_power",false))
		lobby_splash = bool(cfg.get_value("settings","lobby_splash",false))
		sound.music_enabled = bool(cfg.get_value("settings","music",true))
		sound.effects_enabled = bool(cfg.get_value("settings","effects",true))
		sound.set_levels(float(cfg.get_value("settings","music_level",0.5)),float(cfg.get_value("settings","effects_level",0.7)))
	Engine.max_fps = 30 if low_power else 60
	music_button.text = "Música" if sound.music_enabled else "Música off"
	effects_button.text = "Efeitos" if sound.effects_enabled else "Efeitos off"

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings","reduce_motion",reduce_motion)
	cfg.set_value("settings","low_power",low_power)
	cfg.set_value("settings","lobby_splash",lobby_splash)
	cfg.set_value("settings","music",sound.music_enabled)
	cfg.set_value("settings","effects",sound.effects_enabled)
	cfg.set_value("settings","music_level",sound.music_level)
	cfg.set_value("settings","effects_level",sound.effects_level)
	if cfg.save(save_path + ".settings") != OK:
		note.text = "Não foi possível salvar os ajustes."

func _missions() -> void:
	profile.sync_day()
	_screen("missions","Missões e conquistas")
	var line := HBoxContainer.new()
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(line)
	var daily := _panel(line)
	_label(daily,"Missões diárias • UTC",20)
	for i in range(Progression.DAILY.size()):
		var task: Array = Progression.DAILY[i]
		var count: int = mini(profile.daily_counts[task[0]],task[2])
		var btn := _button(daily,"%s | %d/%d | +%d ouro%s" % [task[1],count,task[2],task[3]," (resgatado)" if profile.daily_claimed.has(i) else ""],_claim_daily.bind(i))
		btn.add_theme_font_size_override("font_size",13)
		btn.disabled = count < task[2] or profile.daily_claimed.has(i)
	var awards := _panel(line)
	_label(awards,"Conquistas permanentes",20)
	for i in range(Progression.ACHIEVEMENTS.size()):
		var task: Array = Progression.ACHIEVEMENTS[i]
		var btn := _button(awards,"%s | +%d ouro / %d cristais%s" % [task[1],task[3],task[4]," (OK)" if profile.achievements.has(i) else ""],_claim_award.bind(i))
		btn.add_theme_font_size_override("font_size",13)
		btn.disabled = profile.achievement_progress(i) < task[2] or profile.achievements.has(i)
	note.text = "Complete objetivos e toque para resgatar. Renovação diária à meia-noite UTC."

func _claim_daily(index: int) -> void:
	if profile.claim_daily(index):
		_missions()
		_persist()

func _claim_award(index: int) -> void:
	if profile.claim_achievement(index):
		_missions()
		_persist()

func _relics() -> void:
	_screen("relics","Relíquias • "+str(Roster.HEROES[collection_id][1]))
	var panel := _panel(body)
	_label(panel,"Uma relíquia por herói. Cada peça é única.",16)
	var grid := GridContainer.new()
	grid.columns = 2
	panel.add_child(grid)
	for i in range(Progression.RELICS.size()):
		var item: Array = Progression.RELICS[i]
		var owner: String = ""
		for id in profile.equipped:
			if profile.equipped[id] == i:
				owner = " | "+str(Roster.HEROES[id][1])
		var btn := _button(grid,"%s [%s]\nHP +%d / ATK +%d / DEF +%d%s" % [item[0],item[1],item[2],item[3],item[4],owner if profile.cleared >= item[5] else " | Fase %d" % item[5]],_equip_relic.bind(i))
		btn.custom_minimum_size.y = 64
		btn.icon = Art.relic(i)
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size",13)
		btn.disabled = profile.cleared < item[5]
		_accent(btn,_rarity_color(item[1]))
	var actions := HBoxContainer.new()
	panel.add_child(actions)
	_button(actions,"Remover relíquia",_equip_relic.bind(-1))
	_button(actions,"Voltar",_collection)
	note.text = "Equipar uma peça em outro herói transfere a relíquia. Sem custo."

func _equip_relic(index: int) -> void:
	if profile.equip(collection_id,index):
		_relics()
		_persist()

func _history_page() -> void:
	_screen("history","Histórico de combate")
	var panel := _panel(body)
	_label(panel,"Vitórias %d  |  Derrotas %d  |  Empates %d" % [profile.totals["Vitória"],profile.totals["Derrota"],profile.totals["Empate"]],20)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	var entries := VBoxContainer.new()
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(entries)
	for record in profile.records:
		_label(entries,"%s  •  %s  •  %d turnos" % [Endgame.title(record.get("mode","campaign"),record.get("index",record["stage"]) if record.get("mode","campaign") != "campaign" else record["stage"]),record["result"],record["turns"]],16)
	if profile.records.is_empty():
		_label(entries,"Nenhuma batalha registrada nesta versão.",16)
	_button(panel,"Voltar",_home)

func _tutorial() -> void:
	_screen("tutorial","Guia do viajante")
	var panel := _panel(body)
	var lesson: Dictionary = Journey.LESSONS[tutorial_step]
	_label(panel,"%d/4  •  %s" % [tutorial_step+1,lesson["title"]],25)
	_progress(panel,tutorial_step+1,4)
	var message := _label(panel,lesson["text"],20)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if tutorial_step == 1:
		_button(panel,"Treinar combate sem gastar recursos",_practice_start)
	var row := HBoxContainer.new()
	panel.add_child(row)
	_button(row,"Anterior",_tutorial_move.bind(-1)).disabled = tutorial_step == 0
	_button(row,"Concluir" if tutorial_step == 3 else "Próximo",_tutorial_move.bind(1))
	_button(row,"Pular guia",_tutorial_skip)

func _tutorial_skip() -> void:
	profile.tutorial_seen = true
	tutorial_step = 0
	_home()
	_persist()

func _practice_start() -> void:
	practice = Battle.new()
	practice_turns = 0
	var ids: Array[int] = [1,0,2,3]
	var levels: Array[int] = [2,2,2,2]
	var zeros: Array[int] = [0,0,0,0]
	if not practice.reset(ids,levels,1,zeros,zeros,401):
		return
	_screen("practice","Treino de combate")
	var panel := _panel(body)
	_label(panel,"Simulação isolada • sem recompensas ou custos",20)
	practice_label = _label(panel,"",18)
	practice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	practice_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	practice_button = _button(panel,"Executar próximo turno",_practice_step)
	practice_button.custom_minimum_size.y = 44
	_button(panel,"Voltar ao guia",_tutorial)
	_practice_refresh()

func _practice_refresh() -> void:
	var actor: int = practice.actor()
	var last: String = "A velocidade determina quem age primeiro." if practice.history.is_empty() else practice.history[-1]
	var next: String = str(practice.units[actor]["name"]) if actor >= 0 else practice.outcome
	practice_label.text = "Turnos: %d | Próximo: %s\n%s\nEnergia cheia ativa Ultimate automaticamente." % [practice_turns,next,last]
	practice_button.disabled = actor < 0 or practice_turns >= 400

func _practice_step() -> void:
	if page != "practice" or practice.actor() < 0 or practice_turns >= 400:
		return
	if practice.step():
		practice_turns += 1
	_practice_refresh()

func _tutorial_move(direction: int) -> void:
	if tutorial_step == 3 and direction == 1:
		profile.tutorial_seen = true
		tutorial_step = 0
		_home()
		_persist()
	else:
		tutorial_step = clampi(tutorial_step+direction,0,3)
		_tutorial()

func _backup_page() -> void:
	_screen("backup","Backup portátil")
	var panel := _panel(body)
	var label := _label(panel,"Guarde o código fora do aplicativo antes de desinstalar. A restauração substitui o progresso local; não é sincronização online.",16)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	backup_input = TextEdit.new()
	backup_input.size_flags_vertical = Control.SIZE_EXPAND_FILL
	backup_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	backup_input.placeholder_text = "Cole aqui o código de backup..."
	panel.add_child(backup_input)
	var row := HBoxContainer.new()
	panel.add_child(row)
	_button(row,"Gerar código",_export_backup)
	_button(row,"Copiar",_copy_backup)
	_button(row,"Restaurar...",_confirm_backup)
	_button(row,"Voltar",_settings)

func _export_backup() -> void:
	backup_input.text = profile.export_code()
	note.text = "Código gerado. Guarde uma cópia fora do jogo."

func _copy_backup() -> void:
	DisplayServer.clipboard_set(backup_input.text)
	note.text = "Código enviado à área de transferência, se permitido pelo dispositivo."

func _confirm_backup() -> void:
	var candidate = Profile.new()
	if not candidate.import_code(backup_input.text):
		note.text = "Código inválido. O progresso atual não foi alterado."
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Substituir progresso?"
	dialog.dialog_text = "Restaurar fase %d e %d heróis? O progresso atual será substituído." % [candidate.stage,candidate.heroes.size()]
	add_child(dialog)
	dialog.confirmed.connect(func():
		if candidate.save(save_path):
			profile = candidate
			selected_stage = profile.stage
			_home()
			note.text = "Backup restaurado."
		else:
			note.text = "Falha ao gravar backup; perfil em memória preservado."
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func _endgame_page() -> void:
	mode = "campaign"
	survival_carry.clear()
	_screen("endgame","Desafios celestiais")
	var line := HBoxContainer.new()
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(line)
	var tower := _panel(line)
	_label(tower,"TORRE CELESTIAL",19).modulate = Color("#F4C66B")
	_label(tower,"Recorde: %d/%d" % [profile.tower_best,Endgame.TOWER_MAX],16)
	_thin_bar(_progress(tower,profile.tower_best,Endgame.TOWER_MAX),Color("#F4C66B"),7)
	var description := _label(tower,"12 andares. A dificuldade aumenta a cada vitória. Prêmios únicos por andar.",16)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var t := _button(tower,"Subir andar %d" % (profile.tower_best+1) if profile.tower_best < Endgame.TOWER_MAX else "Torre concluída",_choose_challenge.bind("tower",profile.tower_best+1))
	t.disabled = not profile.can_challenge("tower",profile.tower_best+1)
	_label(tower,"Libera na fase 8",13)
	var survival := _panel(line)
	_label(survival,"SOBREVIVÊNCIA",19).modulate = Color("#52D4A5")
	_label(survival,"Recorde: %d/5 ondas" % profile.survival_best,16)
	_thin_bar(_progress(survival,profile.survival_best,5),Color("#52D4A5"),7)
	var desc := _label(survival,"Cinco ondas. Vida restante é mantida; heróis caídos não voltam. Energia e efeitos reiniciam.",16)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_button(survival,"Iniciar expedição",_choose_challenge.bind("survival",1)).disabled = not profile.can_challenge("survival",1)
	_label(survival,"Libera na fase 12",13)
	var bosses := _panel(line)
	_label(bosses,"PROVAÇÕES",19).modulate = Color("#B39AF3")
	for i in range(1,4):
		var button := _button(bosses,Endgame.title("boss",i)+(" • OK" if profile.boss_claims.has(i) else ""),_choose_challenge.bind("boss",i))
		button.disabled = not profile.can_challenge("boss",i)
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_label(bosses,"Prêmio único por chefe",13)
	note.text = "Desafios não alteram o progresso da campanha. Recompensas por novos marcos."

func _choose_challenge(kind: String,index: int) -> void:
	if kind == "survival" and index != 1:
		return
	if not profile.can_challenge(kind,index):
		return
	mode = kind
	challenge_index = index
	survival_carry.clear()
	_formation()

func _next_wave() -> void:
	if replay_online:
		if not running and replay_wave + 1 < replay_waves.size():
			replay_wave += 1
			_replay_launch()
		return
	if running or mode != "survival" or battle.outcome != "Vitória" or challenge_index >= Endgame.WAVES or survival_carry.size() != 4:
		return
	challenge_index += 1
	_launch(profile.team.duplicate())

func _leave_battle() -> void:
	if replay_online:
		replay_online = false
		replay_waves.clear()
		_cloud_page(cloud_tab)
		return
	if mode == "campaign":
		_campaign()
	else:
		_endgame_page()

func _estimate_power(ids: Array[int]) -> int:
	var model = Battle.new()
	var levels: Array[int] = []
	var gear: Array[int] = []
	var ranks: Array[int] = []
	var relics: Array[Dictionary] = []
	var bonds: Array[int] = []
	for id in ids:
		levels.append(profile.heroes[id]["level"])
		gear.append(profile.heroes[id]["gear"])
		ranks.append(profile.heroes[id]["rank"])
		relics.append(profile.relic_bonus(id))
		bonds.append(profile.affinity_shield(id,ids))
	if not model.reset(ids,levels,1,gear,ranks,42,relics,{},[],bonds):
		return 0
	var power: int = 0
	for i in range(4):
		var u: Dictionary = model.units[i]
		power += roundi(u["max_hp"]*0.3+u["atk"]*3+u["def"]*3+u["speed"]*2+u["shield"]*0.5)
	return power

func _presets_page() -> void:
	_screen("presets","Equipes e afinidades")
	var panel := _panel(body)
	for slot in range(3):
		var row := HBoxContainer.new()
		panel.add_child(row)
		var names := PackedStringArray()
		for id in profile.presets.get(slot,[]):
			names.append(str(Roster.HEROES[id][1]))
		var label := _label(row,"Equipe %d: %s" % [slot+1,", ".join(names) if not names.is_empty() else "Vazia"],15)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button(row,"Salvar",_save_preset.bind(slot))
		_button(row,"Usar",_load_preset.bind(slot)).disabled = not profile.presets.has(slot)
	_label(panel,"Afinidades atuais • vitórias em conjunto",18)
	var lines := PackedStringArray()
	for i in range(4):
		for j in range(i+1,4):
			var a: int = profile.team[i]
			var b: int = profile.team[j]
			lines.append("%s + %s: %d/10" % [Roster.HEROES[a][1],Roster.HEROES[b][1],profile.affinity.get(Endgame.pair_key(a,b),0)])
	var text := _label(panel,"   |   ".join(lines),14)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(panel,"Voltar à formação",_formation)
	note.text = "5 vitórias: +2 escudo por parceiro. 10: +4. Máximo +12 por herói."

func _save_preset(slot: int) -> void:
	if profile.save_preset(slot):
		_presets_page()
		_persist()

func _load_preset(slot: int) -> void:
	if profile.load_preset(slot):
		_formation()
		_persist()

func _open_chronicle() -> void:
	lore_stage = clampi(selected_stage,1,profile.stage)
	lore_line = 0
	_chronicle()

func _chronicle() -> void:
	if not Lore.unlocked(lore_stage,profile.stage):
		return
	_screen("chronicle","Crônicas da jornada")
	backdrop.texture = Art.background(lore_stage)
	var entry: Array = Lore.STAGES[lore_stage-1]
	var line := HBoxContainer.new()
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(line)
	var portrait := _panel(line)
	var speaker: String = str(entry[1+2*lore_line])
	var row: Array = []
	for hero in Roster.HEROES:
		if hero[0] == speaker:
			row = hero
			break
	_feature(portrait,speaker,Color("#F4C66B") if row[2] == "Solar" else Color("#B39AF3"),140,true)
	var name_label := _label(portrait,str(row[1]),22)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var panel := _panel(line)
	panel.get_parent().size_flags_stretch_ratio = 1.6
	_label(panel,Lore.CHAPTERS[Lore.chapter(lore_stage)],16).modulate = Color("#F4C66B")
	var title := _label(panel,"%02d • %s" % [lore_stage,entry[0]],23)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore_text = _label(panel,str(entry[2+2*lore_line]),20)
	lore_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_label(panel,"Diálogo %d/2" % (lore_line+1),14)
	var choices := HBoxContainer.new()
	panel.add_child(choices)
	_button(choices,"Anterior",_lore_move.bind(-1)).disabled = lore_line == 0 and lore_stage == 1
	_button(choices,"Próximo",_lore_move.bind(1)).disabled = lore_line == 1 and lore_stage >= profile.stage
	var actions := HBoxContainer.new()
	body.add_child(actions)
	_button(actions,"Voltar à campanha",_campaign)
	_accent(_button(actions,"Preparar batalha",_choose_stage.bind(lore_stage)),Color("#F4C66B"))
	note.text = "A narrativa é opcional e pode ser relida. A batalha continua automática."

func _lore_move(direction: int) -> void:
	var next: int = (lore_stage-1)*2+lore_line+direction
	if next < 0 or next >= profile.stage*2:
		return
	lore_stage = floori(float(next)/2.0)+1
	lore_line = next%2
	_chronicle()

func _hero_story() -> void:
	var hero: Array = Roster.HEROES[collection_id]
	var data: Array = Lore.HEROES[hero[0]]
	_screen("hero_story","Arquivo dos heróis")
	var line := HBoxContainer.new()
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(line)
	var portrait := _panel(line)
	var tint: Color = _rarity_color(Roster.RARITY[collection_id])
	_feature(portrait,hero[0],tint,170,true)
	_label(portrait,"%s • %s" % [hero[1],Roster.RARITY[collection_id]],20)
	var panel := _panel(line)
	panel.get_parent().size_flags_stretch_ratio = 1.5
	var heading := _label(panel,str(data[0]),24)
	heading.modulate = tint
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var story := _label(panel,str(data[1]),19)
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_label(panel,"ULTIMATE • "+str(hero[8]),16).modulate = tint
	var skill := _label(panel,str(data[2]),17)
	skill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(body,"Voltar à coleção",_collection)
