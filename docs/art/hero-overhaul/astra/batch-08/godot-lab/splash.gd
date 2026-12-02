extends Control
## Standalone presentation component. Time is explicit, so looping and reduced motion are deterministic.
const PERIOD: float = 8.0
const MASTER_PERIOD: float = 16.0
const ART = preload("res://assets/astra_splash.png")
const PLATE = preload("res://assets/static_plate.png")
const HAIR_ARC = preload("res://assets/hair_arc.png")
const HAIR_LOCK = preload("res://assets/hair_lock.png")
const CLOTH_FOLD = preload("res://assets/cloth_fold.png")
const CLOTH_TIP = preload("res://assets/cloth_tip.png")
const HAIR_UPPER = preload("res://assets/hair_upper.png")
const HAIR_CROWN_STREAM = preload("res://assets/hair_crown_stream.png")
const HAIR_LEFT_TRAILS = preload("res://assets/hair_left_trails.png")
const HAIR_MIDDLE_STREAM = preload("res://assets/hair_middle_stream.png")
const HAIR_UNDER_ARM = preload("res://assets/hair_under_arm.png")
const HAIR_RIGHT_WISPS = preload("res://assets/hair_right_wisps.png")
const SPECULAR = preload("res://assets/specular_fields.png")
const GAZE = preload("res://assets/gaze_field.png")
const VIDEO = preload("res://assets/astra_splash_720p.ogv")
const EFFECT = preload("res://splash.gdshader")
var elapsed: float = 0.0
var paused: bool = false
var reduced: bool = false
var effects_enabled: bool = true
var gaze_enabled: bool = true
var wind_enabled: bool = true
var shine_enabled: bool = true
var video_mode: bool = true
var player: VideoStreamPlayer
var still: TextureRect
var surface: ColorRect
var material_fx: ShaderMaterial
var sparks: Node2D
var hud: Label

func _ready() -> void:
    clip_contents = true
    surface = ColorRect.new()
    surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(surface)
    surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    material_fx = ShaderMaterial.new()
    material_fx.shader = EFFECT
    material_fx.set_shader_parameter("artwork", ART)
    material_fx.set_shader_parameter("static_plate", PLATE)
    material_fx.set_shader_parameter("hair_arc", HAIR_ARC)
    material_fx.set_shader_parameter("hair_lock", HAIR_LOCK)
    material_fx.set_shader_parameter("cloth_fold", CLOTH_FOLD)
    material_fx.set_shader_parameter("cloth_tip", CLOTH_TIP)
    material_fx.set_shader_parameter("hair_upper", HAIR_UPPER)
    material_fx.set_shader_parameter("hair_crown_stream", HAIR_CROWN_STREAM)
    material_fx.set_shader_parameter("hair_left_trails", HAIR_LEFT_TRAILS)
    material_fx.set_shader_parameter("hair_middle_stream", HAIR_MIDDLE_STREAM)
    material_fx.set_shader_parameter("hair_under_arm", HAIR_UNDER_ARM)
    material_fx.set_shader_parameter("hair_right_wisps", HAIR_RIGHT_WISPS)
    material_fx.set_shader_parameter("specular_fields", SPECULAR)
    material_fx.set_shader_parameter("gaze_field", GAZE)
    material_fx.set_shader_parameter("source_aspect", float(ART.get_width()) / float(ART.get_height()))
    surface.material = material_fx
    sparks = preload("res://sparks.gd").new()
    add_child(sparks)
    player = VideoStreamPlayer.new()
    player.stream = VIDEO
    player.expand = true
    player.loop = true
    player.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(player)
    still = TextureRect.new()
    still.texture = ART
    still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    still.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(still)
    still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud = Label.new()
    hud.text = "ASTRA  |  SPLASH LAB\nSpace: pause  •  R: restart  •  M: reduced motion  •  V: particles  •  G: gaze  •  W: wind  •  L: reflections  •  H: hide HUD  •  F: fullscreen"
    hud.position = Vector2(20, 18)
    hud.add_theme_color_override("font_shadow_color", Color(0.05, 0.025, 0.09, 0.95))
    hud.add_theme_constant_override("shadow_offset_x", 2)
    hud.add_theme_constant_override("shadow_offset_y", 2)
    hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(hud)
    resized.connect(_refresh)
    _apply_playback_mode()
    _refresh()

func phase_at(seconds: float) -> float:
    return fposmod(seconds, PERIOD) / PERIOD

func gaze_at(seconds: float) -> float:
    var t: float = fposmod(seconds, PERIOD)
    return smoothstep(1.5, 2.0, t) * (1.0 - smoothstep(7.0, 7.7, t))

func cover_scale(view: Vector2, source: Vector2) -> Vector2:
    var a: float = view.x / maxf(view.y, 1.0)
    var b: float = source.x / source.y
    return Vector2(minf(1.0, a / b), minf(1.0, b / a))

func _refresh() -> void:
    if material_fx == null:
        return
    material_fx.set_shader_parameter("viewport_aspect", size.x / maxf(size.y, 1.0))
    material_fx.set_shader_parameter("phase", phase_at(elapsed))
    material_fx.set_shader_parameter("sword_cycle", 1.0 if fposmod(elapsed, MASTER_PERIOD) < PERIOD else 0.0)
    material_fx.set_shader_parameter("strength", 0.0 if reduced else 1.0)
    material_fx.set_shader_parameter("gaze_amount", gaze_at(elapsed) if gaze_enabled and not reduced else 0.0)
    material_fx.set_shader_parameter("wind_strength", 1.0 if wind_enabled else 0.0)
    material_fx.set_shader_parameter("shine_strength", 1.0 if shine_enabled else 0.0)
    sparks.set("phase", phase_at(elapsed))
    sparks.set("view_size", size)
    sparks.visible = effects_enabled and not reduced and not video_mode
    sparks.queue_redraw()
    if player != null:
        var fit: float = maxf(size.x / 1280.0, size.y / 720.0)
        player.size = Vector2(1280.0, 720.0) * fit
        player.position = (size - player.size) * 0.5
        player.paused = paused or reduced
        var label_time: float = player.stream_position if video_mode and not reduced else elapsed
        var mode_label: String = "STILL" if reduced else ("VIDEO" if video_mode else "SHADER")
        hud.text = "ASTRA | %s | %.2f s | %s\nSpace: pause | R: restart | P: video/shader | M: reduced | W/L/G/V: shader effects | H: HUD | F: fullscreen" % [mode_label, label_time, "PAUSED" if paused else "PLAY"]

func _apply_playback_mode() -> void:
    if player == null:
        return
    surface.visible = not video_mode and not reduced
    still.visible = reduced
    player.visible = video_mode and not reduced
    if player.visible:
        if not player.is_playing():
            player.play()
        player.paused = paused
    else:
        player.stop()

func _process(delta: float) -> void:
    if not paused and not reduced:
        elapsed = fposmod(elapsed + delta, MASTER_PERIOD)
        _refresh()

func _unhandled_key_input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    match event.keycode:
        KEY_SPACE: paused = not paused
        KEY_R:
            elapsed = 0.0
            if player.visible:
                player.stop()
                player.play()
        KEY_P:
            video_mode = not video_mode
            elapsed = 0.0
        KEY_M: reduced = not reduced
        KEY_V:
            video_mode = false
            effects_enabled = not effects_enabled
        KEY_G:
            video_mode = false
            gaze_enabled = not gaze_enabled
        KEY_W:
            video_mode = false
            wind_enabled = not wind_enabled
        KEY_L:
            video_mode = false
            shine_enabled = not shine_enabled
        KEY_H: hud.visible = not hud.visible
        KEY_F:
            var mode = DisplayServer.window_get_mode()
            DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
    _apply_playback_mode()
    _refresh()
