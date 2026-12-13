class_name VfxVehiclePreview
extends VBoxContainer

const VfxPreviewSharedStateModel := preload("res://src/preview/vfx_preview_shared_state.gd")
const VfxVehiclePreviewCanvasModel := preload("res://src/preview/vfx_vehicle_preview_canvas.gd")
const VfxVehicleProfileEditSessionModel := preload("res://src/model/vehicle_profiles/vfx_vehicle_profile_edit_session.gd")
const VfxPreviewRendererFactoryModel := preload("res://src/preview/rendering/vfx_preview_renderer_factory.gd")
const VfxPreviewAssetRegistryModel := preload("res://src/preview/rendering/vfx_preview_asset_registry.gd")
const VfxPreviewAssetResolverModel := preload("res://src/preview/rendering/vfx_preview_asset_resolver.gd")
const VfxPreviewRenderRuntimeModel := preload("res://src/preview/rendering/vfx_preview_render_runtime.gd")
const VfxPreviewPlaybackControllerModel := preload("res://src/preview/rendering/vfx_preview_playback_controller.gd")
const BOOST_RISE_SECONDS := 0.08
const BOOST_FALL_SECONDS := 0.3
const DEFENSE_IMPACT_DECAY_SECONDS := 0.5
# drift_active Game smoothing (Drift Master): linear rise 0.05 s, fall 0.4 s. The Drift button holds 1 for a typical 0.5 s drift.
const DRIFT_RISE_SECONDS := 0.05
const DRIFT_FALL_SECONDS := 0.4
const PREVIEW_DRIFT_HOLD_SECONDS := 0.5
# battle_engaged Game smoothing (Wheel to Wheel, rear car of a battle): linear rise 0.1 s, fall 0.4 s.
const BATTLE_RISE_SECONDS := 0.1
const BATTLE_FALL_SECONDS := 0.4
# brake_active Game smoothing (tail lights, CarAgent _brake_command > 0.05): linear rise 0.05 s, fall 0.25 s.
const BRAKE_RISE_SECONDS := 0.05
const BRAKE_FALL_SECONDS := 0.25
# Preview-only starting radius (≈ Shockwave 80 world px at the default game scale); the Game supplies the real value.
const PREVIEW_EFFECT_RADIUS_SOURCE_PX := 840.0
const VfxPreviewCanvasRenderHostModel := preload("res://src/preview/rendering/vfx_preview_canvas_render_host.gd")
const VfxPerformancePolicyModel := preload("res://src/performance/vfx_performance_policy.gd")
const VfxPreviewLodFilterModel := preload("res://src/performance/vfx_preview_lod_filter.gd")
const VfxPreviewRuntimeInputStateModel := preload("res://src/preview/runtime_modulation/vfx_preview_runtime_input_state.gd")
const VfxPreviewEquipmentCatalogModel := preload("res://src/preview/equipment/vfx_preview_equipment_catalog.gd")

var _shared_state: RefCounted = VfxPreviewSharedStateModel.new()
var _profile_session: RefCounted
var _profile_repository: RefCounted
var _profile_documents_by_path: Dictionary = {}
var _edit_zoom := 2.0
var _schema_registry: RefCounted
var _performance_policy: RefCounted
var _base_render_plan: RefCounted
var _active_render_plan: RefCounted
var _render_runtime: RefCounted
var _playback: RefCounted
var _renderer_factory: RefCounted
var _asset_resolver: RefCounted
var _render_hosts: Dictionary = {}
var _preview_status := "PREVIEW — NO VALID PLAN"
var _preview_phase := ""
var _preview_lod_level := "HIGH"
var _preview_as_npc := false # "NPC로 보기": hide HERO layers like the Game does for non-player cars
var _preview_tint := Color.WHITE # "Tint": Game start option tint_rgb
var _runtime_input_state: RefCounted
var _runtime_input_values_by_name: Dictionary = {}
var _boost_ramp_target := -1.0
var _defense_impact_decaying := false
# Seconds left in a simulated drift (Drift button); < 0 when idle, 0 while falling.
var _drift_hold_left := -1.0
# battle_engaged ramp target from the Battle toggle; < 0 while the slider drives it directly.
var _battle_ramp_target := -1.0
# brake_active ramp target from the Brake toggle; < 0 while the slider drives it directly.
var _brake_ramp_target := -1.0
var _equipment_catalog: RefCounted
var _equipment_enabled := true
var _equipment_mark_id := "mk1"
var _equipment_retract_elapsed := -1.0
# Seconds into the deploy pre-roll that runs before VFX START; -1 when not deploying.
var _equipment_deploy_elapsed := -1.0
var _equipment_deploy_generation := -1
var _equipment_deploy_playback: RefCounted


func _ready() -> void:
	_configure_canvases()
	_configure_controls()
	_configure_render_hosts()
	_ensure_authoring_lod_ui()
	_ensure_equipment_ui()
	_ensure_link_ui()
	_update_preview_status_label()
	_rebuild_render_runtime()


func set_shared_state(shared_state: RefCounted) -> void:
	_shared_state = shared_state if shared_state != null else VfxPreviewSharedStateModel.new()
	_configure_canvases()
	_rebuild_track_scales()
	_rebuild_render_runtime()


func shared_state() -> RefCounted:
	return _shared_state


func set_edit_zoom(edit_zoom: float) -> void:
	if is_equal_approx(edit_zoom, 2.0) or is_equal_approx(edit_zoom, 4.0):
		_edit_zoom = edit_zoom
		var edit_canvas: Control = _edit_canvas()
		if edit_canvas != null:
			edit_canvas.set_view_zoom(_edit_zoom)
		_rebuild_render_runtime()


func edit_zoom() -> float:
	return _edit_zoom


func set_profile_data(profile_data: Dictionary) -> void:
	_shared_state.set_profile_data(profile_data)
	_rebuild_anchor_controls()
	_request_edit_scroll_center()
	_rebuild_render_runtime()


func set_profile_edit_session(profile_session: RefCounted) -> void:
	_profile_session = profile_session
	if _profile_session != null:
		_shared_state.set_profile_data(_profile_session.working_copy())
	_rebuild_anchor_controls()
	_request_edit_scroll_center()
	_rebuild_render_runtime()


func set_profile_repository(profile_repository: RefCounted) -> void:
	_profile_repository = profile_repository


func set_profile_documents(profile_documents: Array) -> void:
	_profile_documents_by_path = {}
	for document in profile_documents:
		if document != null and not str(document.source_path).is_empty():
			_profile_documents_by_path[str(document.source_path)] = document
	if is_node_ready():
		_rebuild_profile_select()


func set_game_scale_contract(game_scale_contract: Dictionary) -> void:
	_shared_state.set_game_scale_contract(game_scale_contract)
	_rebuild_track_scales()
	_rebuild_render_runtime()


func set_schema_registry(schema_registry: RefCounted) -> void:
	_schema_registry = schema_registry
	var policy_result: VfxResult = VfxPerformancePolicyModel.new().load(_schema_registry) if _schema_registry != null else VfxResult.failure([])
	_performance_policy = policy_result.value if policy_result.success else null
	_rebuild_render_runtime()


func set_preview_phase(phase_name: String) -> void:
	_preview_phase = phase_name
	if _playback != null and not _auto_playback_enabled():
		_playback.set_manual_phase(_preview_phase)
		_present_render_packets()


func apply_render_plan(render_plan: RefCounted) -> void:
	if render_plan == null:
		return
	_base_render_plan = render_plan
	_apply_preview_lod()


func set_preview_lod_level(lod_level: String) -> void:
	if not ["HIGH", "MEDIUM", "LOW"].has(lod_level):
		return
	_preview_lod_level = lod_level
	var lod_select := get_node_or_null("PreviewControls/PerformanceRow/LodSelect") as OptionButton
	if lod_select != null:
		for index in lod_select.item_count:
			if lod_select.get_item_text(index) == lod_level:
				lod_select.select(index)
	_apply_preview_lod()


func preview_lod_level() -> String:
	return _preview_lod_level


func set_preview_as_npc(enabled: bool) -> void:
	_preview_as_npc = enabled
	var toggle := get_node_or_null("PreviewControls/PerformanceRow/PreviewAsNpc") as CheckBox
	if toggle != null and toggle.button_pressed != enabled:
		toggle.set_pressed_no_signal(enabled)
	_apply_preview_lod()


func preview_as_npc() -> bool:
	return _preview_as_npc


# Mirrors the Game start option tint_rgb (talent.activation_impact: white art, coloured per talent): RGB multiplied into
# every effect render host. Screen UI hosts keep their colour.
func set_preview_tint(color: Color) -> void:
	_preview_tint = Color(color.r, color.g, color.b, 1.0)
	for key in _render_hosts:
		var host := _render_hosts[key] as Node2D
		if host != null and not str(key).ends_with(":SCREEN_UI"):
			host.modulate = _preview_tint
	var picker := get_node_or_null("PreviewControls/PerformanceRow/PreviewTint") as ColorPickerButton
	if picker != null and not picker.color.is_equal_approx(_preview_tint):
		picker.color = _preview_tint


func preview_tint() -> Color:
	return _preview_tint


func _apply_preview_lod() -> void:
	if _base_render_plan == null:
		return
	if _performance_policy == null:
		_active_render_plan = _base_render_plan
	else:
		var filtered: VfxResult = VfxPreviewLodFilterModel.new().filter(_base_render_plan, _preview_lod_level, _performance_policy)
		_active_render_plan = filtered.value if filtered.success else _base_render_plan
	if _preview_as_npc:
		_active_render_plan = VfxPreviewLodFilterModel.new().without_importances(_active_render_plan, ["HERO"])
	_preview_status = "PREVIEW READY"
	_rebuild_render_runtime()


func active_render_plan() -> RefCounted:
	return _active_render_plan


func set_runtime_input_value(input_name: String, value: float) -> bool:
	if _active_render_plan == null or _runtime_input_state == null:
		return false
	var program: RefCounted = _active_render_plan.runtime_modulation_program()
	if program == null or not _runtime_input_state.set_named_value(program, input_name, value):
		return false
	var slot: int = program.runtime_input_slot(input_name)
	_runtime_input_values_by_name[input_name] = _runtime_input_state.value_at(slot)
	if _render_runtime != null:
		_render_runtime.set_runtime_input_state(_runtime_input_state)
		_render_runtime.refresh_modulation(_frame_context())
	_present_render_packets()
	return true


func set_preview_validation_state(issues: Array) -> void:
	var has_error := false
	for issue in issues:
		if issue is VfxIssue and issue.severity != "WARNING":
			has_error = true
			break
	if has_error:
		_preview_status = "PREVIEW STALE — VALIDATION ERROR" if _active_render_plan != null else "PREVIEW — VALIDATION ERROR"
		if _active_render_plan == null:
			_clear_render_hosts()
	else:
		_preview_status = "PREVIEW READY" if _active_render_plan != null else "PREVIEW — NO VALID PLAN"
	_update_preview_status_label()


func preview_status_text() -> String:
	return _preview_status


func set_layer_context(layer_context: RefCounted) -> void:
	_shared_state.set_layer_context(layer_context)
	var label := get_node_or_null("PreviewControls/LayerContext") as Label
	if label != null:
		label.text = "No Layer Selected" if layer_context == null else "%s | %s | %s" % [layer_context.layer_id, ", ".join(layer_context.anchor_names()), layer_context.effective_space()]
		label.tooltip_text = label.text


func _process(delta: float) -> void:
	if _shared_state == null:
		return
	if _advance_equipment_deploy_preroll(delta):
		pass
	elif _playback != null and _playback.is_advancing():
		_playback.advance(delta, _frame_context())
		_apply_motion_at_time(_playback.simulation_time())
		_present_render_packets()
	elif _playback == null:
		_apply_motion_at_time(float(_shared_state.motion_time()) + delta)
	_advance_boost_ramp(delta)
	_advance_defense_impact(delta)
	_advance_link(delta)
	_advance_drift_ramp(delta)
	_advance_battle_ramp(delta)
	_advance_brake_ramp(delta)
	_update_equipment_visual(delta)
	_layout_screen_ui_hosts()


func _apply_motion_at_time(next_time: float) -> void:
	match _shared_state.motion_mode():
		"ROTATE":
			_shared_state.set_motion("ROTATE", next_time, Vector2.ZERO, fmod(next_time * 45.0, 360.0))
		"SIMPLE_MOTION":
			_shared_state.set_motion("SIMPLE_MOTION", next_time, Vector2(sin(next_time * 0.9) * 160.0, 0.0), 0.0)
		_:
			_shared_state.set_motion("STATIC", next_time, Vector2.ZERO, 0.0)


func _frame_context() -> Dictionary:
	var scale_result: VfxResult = _shared_state.effective_game_scale()
	var scale: Vector2 = scale_result.value if scale_result.success else Vector2.ONE
	var context := {
		"vehicle_translation_source": _shared_state.vehicle_translation_source(),
		"vehicle_rotation_degrees": _shared_state.vehicle_rotation_degrees(),
		"effective_game_scale": scale
	}
	var link_point: Variant = _link_target_source()
	if link_point is Vector2:
		context["link_target_source"] = link_point
	return context


# --- Linked VFX preview (LINK_STRIP / link_point_t). The Game supplies the real target car each frame.
# 55 world px bind distance (Chain Bind D, design value since 2026-11-26) / 0.08075 world px per source px.
const LINK_BIND_DISTANCE_SOURCE_PX := 681.0
const LINK_LOCK_DECAY_SECONDS := 0.4
const LINK_LOCK_MIN_INTERVAL_SECONDS := 1.0
var _link_target_center := Vector2(300.0, -681.0)
var _link_auto := true
var _link_time := 0.0
var _link_lock_decaying := false
var _link_lock_cooldown := 0.0
var _link_previous_ratio := 0.0


func _active_link_target() -> Dictionary:
	return _active_render_plan.link_target() if _active_render_plan != null and _active_render_plan.has_method("link_target") else {}


## Target car anchor point in host source px, or null when the preset has no link.
func _link_target_source() -> Variant:
	var link: Dictionary = _active_link_target()
	if link.is_empty() or _shared_state == null:
		return null
	var anchors: Dictionary = _shared_state.profile_data().get("anchors", {}) if _shared_state.profile_data().get("anchors", {}) is Dictionary else {}
	var anchor: Variant = anchors.get(str(link.get("target_anchor", "CENTER")), [0.0, 0.0])
	var offset: Variant = link.get("target_offset", [0.0, 0.0])
	return _link_target_center + Vector2(float(anchor[0]), float(anchor[1])) + Vector2(float(offset[0]), float(offset[1]))


func set_link_target_center(center: Vector2) -> void:
	_link_target_center = center
	_apply_link_state(0.0)


func link_target_center() -> Vector2:
	return _link_target_center


func set_link_auto(enabled: bool) -> void:
	_link_auto = enabled


## Mirrors the Game: link_lock_pulse jumps to 1 when speed matching starts, then decays linearly over 0.4 s.
func trigger_link_lock() -> void:
	if set_runtime_input_value("link_lock_pulse", 1.0):
		_link_lock_decaying = true
		_link_lock_cooldown = LINK_LOCK_MIN_INTERVAL_SECONDS


func _advance_link(delta: float) -> void:
	if _active_link_target().is_empty():
		_sync_link_target_car()
		return
	if _link_auto:
		_link_time += delta
		# Gap breathes 0.7D..1.45D (corner/slip stretch) while the lateral offset drifts by about a lane.
		_link_target_center = Vector2(300.0 + 70.0 * sin(_link_time * 0.37), -LINK_BIND_DISTANCE_SOURCE_PX * (1.08 + 0.38 * sin(_link_time * 0.55)))
	_apply_link_state(delta)


func _apply_link_state(delta: float) -> void:
	_sync_link_target_car()
	if _active_link_target().is_empty():
		return
	var ratio := clampf(maxf(-_link_target_center.y, 0.0) / LINK_BIND_DISTANCE_SOURCE_PX, 0.0, 2.0)
	set_runtime_input_value("link_distance_ratio", ratio)
	_link_lock_cooldown = maxf(_link_lock_cooldown - delta, 0.0)
	if _link_auto and _link_previous_ratio < 1.0 and ratio >= 1.0 and _link_lock_cooldown <= 0.0:
		trigger_link_lock()
	_link_previous_ratio = ratio
	if _link_lock_decaying and _runtime_input_values_by_name.has("link_lock_pulse"):
		var next := maxf(float(_runtime_input_values_by_name["link_lock_pulse"]) - delta / LINK_LOCK_DECAY_SECONDS, 0.0)
		set_runtime_input_value("link_lock_pulse", next)
		_link_lock_decaying = next > 0.0
	_sync_link_controls()


func _sync_link_target_car() -> void:
	var center: Variant = _link_target_center if not _active_link_target().is_empty() else null
	for canvas in [_edit_canvas(), _game_canvas()]:
		if canvas != null and canvas.has_method("set_link_target_car"):
			canvas.set_link_target_car(center)


func _ensure_link_ui() -> void:
	var controls := get_node_or_null("PreviewControls") as VBoxContainer
	if controls == null or controls.get_node_or_null("LinkRow") != null:
		return
	var row := HBoxContainer.new()
	row.name = "LinkRow"
	controls.add_child(row)
	var title := Label.new()
	title.text = "LINK TARGET"
	row.add_child(title)
	for spec in [["LinkForwardSlider", "Fwd", 0.0, 1400.0], ["LinkSideSlider", "Side", -600.0, 600.0]]:
		var label := Label.new()
		label.text = str(spec[1])
		row.add_child(label)
		var slider := HSlider.new()
		slider.name = str(spec[0])
		slider.min_value = float(spec[2])
		slider.max_value = float(spec[3])
		slider.custom_minimum_size = Vector2(110.0, 0.0)
		slider.value_changed.connect(_on_link_slider_changed)
		row.add_child(slider)
	var auto := CheckBox.new()
	auto.name = "LinkAuto"
	auto.text = "Auto"
	auto.button_pressed = _link_auto
	auto.toggled.connect(func(enabled: bool) -> void: set_link_auto(enabled))
	row.add_child(auto)
	var lock := Button.new()
	lock.name = "LinkLock"
	lock.text = "Lock"
	lock.pressed.connect(trigger_link_lock)
	row.add_child(lock)
	var ratio := Label.new()
	ratio.name = "LinkRatio"
	row.add_child(ratio)


func _on_link_slider_changed(_value: float) -> void:
	var forward := get_node_or_null("PreviewControls/LinkRow/LinkForwardSlider") as HSlider
	var side := get_node_or_null("PreviewControls/LinkRow/LinkSideSlider") as HSlider
	if forward == null or side == null:
		return
	_link_auto = false
	var auto := get_node_or_null("PreviewControls/LinkRow/LinkAuto") as CheckBox
	if auto != null:
		auto.set_pressed_no_signal(false)
	set_link_target_center(Vector2(side.value, -forward.value))


func _sync_link_controls() -> void:
	var row := get_node_or_null("PreviewControls/LinkRow") as HBoxContainer
	if row == null:
		return
	row.visible = not _active_link_target().is_empty()
	(row.get_node("LinkForwardSlider") as HSlider).set_value_no_signal(-_link_target_center.y)
	(row.get_node("LinkSideSlider") as HSlider).set_value_no_signal(_link_target_center.x)
	(row.get_node("LinkRatio") as Label).text = "ratio %.2f  lock %.2f" % [float(_runtime_input_values_by_name.get("link_distance_ratio", 0.0)), float(_runtime_input_values_by_name.get("link_lock_pulse", 0.0))]


func _configure_render_hosts() -> void:
	if not is_node_ready():
		return
	for canvas_name in ["EDIT", "GAME"]:
		var canvas: Control = _edit_canvas() if canvas_name == "EDIT" else _game_canvas()
		if canvas == null:
			continue
		_ensure_screen_ui_host(canvas_name, canvas)
	_layout_screen_ui_hosts()


func _ensure_screen_ui_host(canvas_name: String, canvas: Control) -> Node2D:
	var key := "%s:SCREEN_UI" % canvas_name
	var existing := _render_hosts.get(key) as Node2D
	if existing != null:
		return existing
	var parent: Node = canvas
	if canvas_name == "EDIT":
		parent = get_node_or_null("PreviewSurface")
	var screen_host := Node2D.new()
	screen_host.name = "%sScreenUiPlaneHost" % canvas_name.capitalize()
	screen_host.z_index = 100
	parent.add_child(screen_host)
	_render_hosts[key] = screen_host
	return screen_host


func _layout_screen_ui_hosts() -> void:
	for canvas_name in ["EDIT", "GAME"]:
		var canvas: Control = _edit_canvas() if canvas_name == "EDIT" else _game_canvas()
		var screen_host := _render_hosts.get("%s:SCREEN_UI" % canvas_name) as Node2D
		if canvas == null or screen_host == null:
			continue
		if canvas_name == "EDIT":
			var scroll := canvas.get_parent() as ScrollContainer
			screen_host.position = scroll.position + scroll.size * 0.5 if scroll != null else canvas.position + canvas.size * 0.5
		else:
			screen_host.position = canvas.position + canvas.size * 0.5


func _rebuild_render_runtime() -> void:
	if not is_node_ready():
		return
	_refresh_equipment_ui()
	_clear_render_hosts()
	_render_runtime = null
	_playback = null
	if _active_render_plan == null or _schema_registry == null:
		_update_preview_status_label()
		return
	_renderer_factory = VfxPreviewRendererFactoryModel.new()
	var configuration: VfxResult = _renderer_factory.validate_configuration(_schema_registry)
	if not configuration.success:
		_preview_status = "PREVIEW — CONFIGURATION ERROR"
		_update_preview_status_label()
		return
	_asset_resolver = VfxPreviewAssetResolverModel.new(VfxPreviewAssetRegistryModel.new())
	_render_runtime = VfxPreviewRenderRuntimeModel.new(_active_render_plan, _shared_state.profile_data(), _schema_registry, _renderer_factory, _asset_resolver)
	_configure_runtime_input_state()
	_render_runtime.set_runtime_input_state(_runtime_input_state)
	_playback = VfxPreviewPlaybackControllerModel.new(_active_render_plan, _render_runtime)
	_playback.set_auto_playback(_auto_playback_enabled())
	if not _auto_playback_enabled():
		_playback.set_manual_phase(_preview_phase)
	_playback.restart(_frame_context())
	if not _render_runtime.issues().is_empty():
		_preview_status = "PREVIEW WARNING — ASSET FALLBACK"
	_update_preview_status_label()
	_present_render_packets()
	_update_runtime_input_controls()
	_apply_link_state(0.0)


func _present_render_packets() -> void:
	if _render_runtime == null:
		return
	var packets: Array = _render_runtime.draw_packets()
	var routed: Dictionary = {}
	for packet in packets:
		if not packet is Dictionary:
			continue
		for canvas_name in ["EDIT", "GAME"]:
			var host: Variant = _render_host_for_packet(canvas_name, packet)
			if host == null:
				continue
			var key := str(host.get_instance_id())
			if not routed.has(key):
				routed[key] = {"host": host, "packets": []}
			routed[key]["packets"].append(packet)
	for host_entry in _render_hosts.values():
		if host_entry is Node and host_entry.has_method("clear_packets") and not routed.has(str(host_entry.get_instance_id())):
			host_entry.clear_packets()
	for route in routed.values():
		var host: Variant = route["host"]
		host.apply_packets(route["packets"])


func _render_host_for_packet(canvas_name: String, packet: Dictionary) -> Node2D:
	var render_plane := str(packet.get("render_plane", ""))
	var effective_space := str(packet.get("space", ""))
	var parent: Node2D
	if render_plane == "SCREEN_UI":
		parent = _ensure_screen_ui_host(canvas_name, _edit_canvas() if canvas_name == "EDIT" else _game_canvas())
	else:
		var canvas: VfxVehiclePreviewCanvas = _edit_canvas() if canvas_name == "EDIT" else _game_canvas()
		parent = canvas.render_plane_host(render_plane, effective_space) if canvas != null else null
	if parent == null:
		return null
	var blend_mode := str(packet.get("blend_mode", "ALPHA"))
	var key := "%s:%s:%s" % [canvas_name, parent.get_path(), blend_mode]
	var host := _render_hosts.get(key) as Node2D
	if host == null:
		host = VfxPreviewCanvasRenderHostModel.new()
		host.name = "RenderHost_%s" % blend_mode
		host.set_blend_mode(blend_mode)
		host.modulate = _preview_tint
		parent.add_child(host)
		_render_hosts[key] = host
	return host


func _clear_render_hosts() -> void:
	for host in _render_hosts.values():
		if host is Node and host.has_method("clear_packets"):
			host.clear_packets()


func _auto_playback_enabled() -> bool:
	var toggle := get_node_or_null("PreviewControls/PlaybackRow/AutoPlayback") as CheckBox
	return toggle == null or toggle.button_pressed


func _update_preview_status_label() -> void:
	var label := get_node_or_null("PreviewControls/PlaybackRow/PreviewStatus") as Label
	if label != null:
		label.text = _preview_status
		label.tooltip_text = _preview_status


func get_future_vfx_host(canvas_name: String) -> Node2D:
	var canvas: Control = _edit_canvas() if canvas_name == "EDIT" else _game_canvas() if canvas_name == "GAME" else null
	return canvas.get_future_vfx_host() if canvas != null else null


func _configure_canvases() -> void:
	var edit_canvas: Control = _edit_canvas()
	var game_canvas: Control = _game_canvas()
	if edit_canvas != null:
		edit_canvas.set_interactive(true)
		edit_canvas.set_view_zoom(_edit_zoom)
		edit_canvas.set_shared_state(_shared_state)
	if game_canvas != null:
		game_canvas.set_interactive(false)
		game_canvas.set_view_zoom(1.0)
		game_canvas.set_shared_state(_shared_state)
	if edit_canvas != null and not edit_canvas.anchor_selected.is_connected(_on_canvas_anchor_selected):
		edit_canvas.anchor_selected.connect(_on_canvas_anchor_selected)
	if edit_canvas != null and not edit_canvas.anchor_dragged.is_connected(_on_canvas_anchor_dragged):
		edit_canvas.anchor_dragged.connect(_on_canvas_anchor_dragged)


func _configure_controls() -> void:
	var profile_select := _profile_select()
	if profile_select != null and not profile_select.item_selected.is_connected(_on_profile_select_changed):
		profile_select.item_selected.connect(_on_profile_select_changed)
	var background_select := get_node_or_null("PreviewControls/DisplayRow/BackgroundSelect") as OptionButton
	if background_select != null and background_select.item_count == 0:
		for mode in ["DARK", "LIGHT", "TRACK_GRAY"]:
			background_select.add_item(mode)
		background_select.item_selected.connect(func(index: int) -> void: _shared_state.set_background_mode(background_select.get_item_text(index)))
	var zoom_select := get_node_or_null("PreviewControls/DisplayRow/EditZoomSelect") as OptionButton
	if zoom_select != null and zoom_select.item_count == 0:
		zoom_select.add_item("EDIT 200%")
		zoom_select.set_item_metadata(0, 2.0)
		zoom_select.add_item("EDIT 400%")
		zoom_select.set_item_metadata(1, 4.0)
		zoom_select.item_selected.connect(func(index: int) -> void: set_edit_zoom(float(zoom_select.get_item_metadata(index))))
	var motion_select := get_node_or_null("PreviewControls/DisplayRow/MotionSelect") as OptionButton
	if motion_select != null and motion_select.item_count == 0:
		for mode in ["STATIC", "ROTATE", "SIMPLE_MOTION"]:
			motion_select.add_item(mode)
		motion_select.item_selected.connect(func(index: int) -> void: _shared_state.set_motion(motion_select.get_item_text(index), 0.0, Vector2.ZERO, 0.0))
	var show_anchors := get_node_or_null("PreviewControls/DisplayRow/ShowAnchors") as CheckBox
	if show_anchors != null and not show_anchors.toggled.is_connected(_on_show_anchors_toggled):
		show_anchors.button_pressed = _shared_state.show_anchors()
		show_anchors.toggled.connect(_on_show_anchors_toggled)
	var anchor_select := _anchor_select()
	if anchor_select != null and not anchor_select.item_selected.is_connected(_on_anchor_select_changed):
		anchor_select.item_selected.connect(_on_anchor_select_changed)
	var anchor_x := _anchor_x()
	var anchor_y := _anchor_y()
	if anchor_x != null and not anchor_x.value_changed.is_connected(_on_anchor_numeric_changed):
		anchor_x.value_changed.connect(_on_anchor_numeric_changed)
	if anchor_y != null and not anchor_y.value_changed.is_connected(_on_anchor_numeric_changed):
		anchor_y.value_changed.connect(_on_anchor_numeric_changed)
	var save_button := get_node_or_null("PreviewControls/ProfileEditRow/SaveProfile") as Button
	if save_button != null and not save_button.pressed.is_connected(_on_save_profile_pressed):
		save_button.pressed.connect(_on_save_profile_pressed)
	var revert_button := get_node_or_null("PreviewControls/ProfileEditRow/RevertProfile") as Button
	if revert_button != null and not revert_button.pressed.is_connected(_on_revert_profile_pressed):
		revert_button.pressed.connect(_on_revert_profile_pressed)
	var play_button := get_node_or_null("PreviewControls/PlaybackRow/PlayButton") as Button
	if play_button != null and not play_button.pressed.is_connected(_on_play_preview_pressed):
		play_button.pressed.connect(_on_play_preview_pressed)
	var pause_button := get_node_or_null("PreviewControls/PlaybackRow/PauseButton") as Button
	if pause_button != null and not pause_button.pressed.is_connected(_on_pause_preview_pressed):
		pause_button.pressed.connect(_on_pause_preview_pressed)
	var restart_button := get_node_or_null("PreviewControls/PlaybackRow/RestartButton") as Button
	if restart_button != null and not restart_button.pressed.is_connected(_on_restart_preview_pressed):
		restart_button.pressed.connect(_on_restart_preview_pressed)
	var auto_playback := get_node_or_null("PreviewControls/PlaybackRow/AutoPlayback") as CheckBox
	if auto_playback != null and not auto_playback.toggled.is_connected(_on_auto_playback_toggled):
		auto_playback.toggled.connect(_on_auto_playback_toggled)
	var speed_slider := get_node_or_null("PreviewControls/RuntimeInputsRow/SpeedNormalizedSlider") as HSlider
	if speed_slider != null and not speed_slider.value_changed.is_connected(_on_runtime_speed_changed):
		speed_slider.value_changed.connect(_on_runtime_speed_changed)
	var load_slider := get_node_or_null("PreviewControls/RuntimeInputsRow/LongitudinalLoadSlider") as HSlider
	if load_slider != null and not load_slider.value_changed.is_connected(_on_runtime_load_changed):
		load_slider.value_changed.connect(_on_runtime_load_changed)
	var turn_rate_slider := get_node_or_null("PreviewControls/RuntimeInputsRow/TurnRateSlider") as HSlider
	if turn_rate_slider != null and not turn_rate_slider.value_changed.is_connected(_on_runtime_turn_rate_changed):
		turn_rate_slider.value_changed.connect(_on_runtime_turn_rate_changed)
	var boost_slider := get_node_or_null("PreviewControls/RuntimeInputsRow/BoostActiveSlider") as HSlider
	if boost_slider != null and not boost_slider.value_changed.is_connected(_on_runtime_boost_changed):
		boost_slider.value_changed.connect(_on_runtime_boost_changed)
	var boost_toggle := get_node_or_null("PreviewControls/RuntimeInputsRow/BoostActiveToggle") as CheckButton
	if boost_toggle != null and not boost_toggle.toggled.is_connected(_on_runtime_boost_toggled):
		boost_toggle.toggled.connect(_on_runtime_boost_toggled)
	var defense_slider := get_node_or_null("PreviewControls/RuntimeInputsRow/DefenseImpactSlider") as HSlider
	if defense_slider != null and not defense_slider.value_changed.is_connected(_on_runtime_defense_impact_changed):
		defense_slider.value_changed.connect(_on_runtime_defense_impact_changed)
	var defense_hit := get_node_or_null("PreviewControls/RuntimeInputsRow/DefenseImpactHit") as Button
	if defense_hit != null and not defense_hit.pressed.is_connected(_on_runtime_defense_hit):
		defense_hit.pressed.connect(_on_runtime_defense_hit)
	var drift_slider := get_node_or_null("PreviewControls/RuntimeInputsRow/DriftActiveSlider") as HSlider
	if drift_slider != null and not drift_slider.value_changed.is_connected(_on_runtime_drift_changed):
		drift_slider.value_changed.connect(_on_runtime_drift_changed)
	var drift_button := get_node_or_null("PreviewControls/RuntimeInputsRow/DriftActivePulse") as Button
	if drift_button != null and not drift_button.pressed.is_connected(_on_runtime_drift_pulse):
		drift_button.pressed.connect(_on_runtime_drift_pulse)
	var battle_slider := get_node_or_null("PreviewControls/RuntimeInputsRow/BattleEngagedSlider") as HSlider
	if battle_slider != null and not battle_slider.value_changed.is_connected(_on_runtime_battle_changed):
		battle_slider.value_changed.connect(_on_runtime_battle_changed)
	var battle_toggle := get_node_or_null("PreviewControls/RuntimeInputsRow/BattleEngagedToggle") as CheckButton
	if battle_toggle != null and not battle_toggle.toggled.is_connected(_on_runtime_battle_toggled):
		battle_toggle.toggled.connect(_on_runtime_battle_toggled)
	var brake_slider := get_node_or_null("PreviewControls/RuntimeInputsRow/BrakeActiveSlider") as HSlider
	if brake_slider != null and not brake_slider.value_changed.is_connected(_on_runtime_brake_changed):
		brake_slider.value_changed.connect(_on_runtime_brake_changed)
	var brake_toggle := get_node_or_null("PreviewControls/RuntimeInputsRow/BrakeActiveToggle") as CheckButton
	if brake_toggle != null and not brake_toggle.toggled.is_connected(_on_runtime_brake_toggled):
		brake_toggle.toggled.connect(_on_runtime_brake_toggled)
	var radius_slider := get_node_or_null("PreviewControls/RuntimeInputsRow/EffectRadiusSlider") as HSlider
	if radius_slider != null and not radius_slider.value_changed.is_connected(_on_runtime_effect_radius_changed):
		radius_slider.value_changed.connect(_on_runtime_effect_radius_changed)
	_rebuild_track_scales()
	_rebuild_profile_select()
	_rebuild_anchor_controls()


func _ensure_authoring_lod_ui() -> void:
	var controls := get_node_or_null("PreviewControls") as VBoxContainer
	if controls == null:
		return
	var row := controls.get_node_or_null("PerformanceRow") as HBoxContainer
	if row == null:
		row = HBoxContainer.new()
		row.name = "PerformanceRow"
		controls.add_child(row)
		var lod_label := Label.new()
		lod_label.text = "AUTHORING LOD"
		row.add_child(lod_label)
		var lod_select := OptionButton.new()
		lod_select.name = "LodSelect"
		for lod_level in ["HIGH", "MEDIUM", "LOW"]:
			lod_select.add_item(lod_level)
		lod_select.select(0)
		lod_select.item_selected.connect(func(index: int) -> void: set_preview_lod_level(lod_select.get_item_text(index)))
		row.add_child(lod_select)
		var npc_toggle := CheckBox.new()
		npc_toggle.name = "PreviewAsNpc"
		npc_toggle.text = "NPC로 보기 (HERO 숨김)"
		npc_toggle.button_pressed = _preview_as_npc
		npc_toggle.toggled.connect(set_preview_as_npc)
		row.add_child(npc_toggle)
		var tint_picker := ColorPickerButton.new()
		tint_picker.name = "PreviewTint"
		tint_picker.text = "Tint (tint_rgb)"
		tint_picker.tooltip_text = "Game start option tint_rgb: multiplies the effect colour (white art such as talent.activation_impact)"
		tint_picker.edit_alpha = false
		tint_picker.color = _preview_tint
		tint_picker.custom_minimum_size = Vector2(110, 0)
		tint_picker.color_changed.connect(set_preview_tint)
		row.add_child(tint_picker)
func _on_play_preview_pressed() -> void:
	if _playback != null:
		_playback.play(_frame_context())


func _on_pause_preview_pressed() -> void:
	if _playback != null:
		_playback.pause()


func _on_restart_preview_pressed() -> void:
	if _playback != null:
		_playback.restart(_frame_context())
		_present_render_packets()


func _on_auto_playback_toggled(enabled: bool) -> void:
	if _playback == null:
		return
	_playback.set_auto_playback(enabled)
	if not enabled:
		_playback.set_manual_phase(_preview_phase)
	else:
		_playback.restart(_frame_context())
	_present_render_packets()


func _on_runtime_speed_changed(value: float) -> void:
	set_runtime_input_value("speed_normalized", value)


func _on_runtime_load_changed(value: float) -> void:
	set_runtime_input_value("longitudinal_load", value)


func _on_runtime_turn_rate_changed(value: float) -> void:
	set_runtime_input_value("turn_rate_normalized", value)


func _on_runtime_boost_changed(value: float) -> void:
	_boost_ramp_target = -1.0
	set_runtime_input_value("boost_active", value)


func _on_runtime_boost_toggled(enabled: bool) -> void:
	_boost_ramp_target = 1.0 if enabled else 0.0


func _on_runtime_effect_radius_changed(value: float) -> void:
	set_runtime_input_value("effect_radius", value)


func _on_runtime_defense_impact_changed(value: float) -> void:
	_defense_impact_decaying = false
	set_runtime_input_value("defense_impact", value)


# Mirrors the Game: a valid defense sets defense_impact to 1, then it decays linearly to 0 over 0.5 s.
func _on_runtime_defense_hit() -> void:
	if set_runtime_input_value("defense_impact", 1.0):
		_defense_impact_decaying = true
		_sync_runtime_slider("DefenseImpactSlider", 1.0)


func _advance_defense_impact(delta: float) -> void:
	if not _defense_impact_decaying or not _runtime_input_values_by_name.has("defense_impact"):
		return
	var next := maxf(float(_runtime_input_values_by_name["defense_impact"]) - delta / DEFENSE_IMPACT_DECAY_SECONDS, 0.0)
	set_runtime_input_value("defense_impact", next)
	_sync_runtime_slider("DefenseImpactSlider", next)
	if next <= 0.0:
		_defense_impact_decaying = false


func _on_runtime_drift_changed(value: float) -> void:
	_drift_hold_left = -1.0
	set_runtime_input_value("drift_active", value)


func _on_runtime_drift_pulse() -> void:
	if _runtime_input_values_by_name.has("drift_active"):
		_drift_hold_left = PREVIEW_DRIFT_HOLD_SECONDS


# Mirrors the Game smoothing of drift_active: rise to 1 in 0.05 s, hold for the drift, fall to 0 in 0.4 s.
func _advance_drift_ramp(delta: float) -> void:
	if _drift_hold_left < 0.0 or not _runtime_input_values_by_name.has("drift_active"):
		return
	var current := float(_runtime_input_values_by_name["drift_active"])
	var target := 1.0 if _drift_hold_left > 0.0 else 0.0
	_drift_hold_left = maxf(_drift_hold_left - delta, 0.0)
	var next := move_toward(current, target, delta / (DRIFT_RISE_SECONDS if target > current else DRIFT_FALL_SECONDS))
	if set_runtime_input_value("drift_active", next):
		_sync_runtime_slider("DriftActiveSlider", next)
	if target == 0.0 and next <= 0.0:
		_drift_hold_left = -1.0


func _on_runtime_battle_changed(value: float) -> void:
	_battle_ramp_target = -1.0
	set_runtime_input_value("battle_engaged", value)


func _on_runtime_battle_toggled(enabled: bool) -> void:
	_battle_ramp_target = 1.0 if enabled else 0.0


func _on_runtime_brake_changed(value: float) -> void:
	_brake_ramp_target = -1.0
	set_runtime_input_value("brake_active", value)


func _on_runtime_brake_toggled(enabled: bool) -> void:
	_brake_ramp_target = 1.0 if enabled else 0.0


# Mirrors the Game smoothing of brake_active: rise to 1 in 0.05 s, fall to 0 in 0.25 s.
func _advance_brake_ramp(delta: float) -> void:
	if _brake_ramp_target < 0.0 or not _runtime_input_values_by_name.has("brake_active"):
		return
	var current := float(_runtime_input_values_by_name["brake_active"])
	if is_equal_approx(current, _brake_ramp_target):
		return
	var next := move_toward(current, _brake_ramp_target, delta / (BRAKE_RISE_SECONDS if _brake_ramp_target > current else BRAKE_FALL_SECONDS))
	if set_runtime_input_value("brake_active", next):
		_sync_runtime_slider("BrakeActiveSlider", next)


# Mirrors the Game smoothing of battle_engaged: rise to 1 in 0.1 s, fall to 0 in 0.4 s.
func _advance_battle_ramp(delta: float) -> void:
	if _battle_ramp_target < 0.0 or not _runtime_input_values_by_name.has("battle_engaged"):
		return
	var current := float(_runtime_input_values_by_name["battle_engaged"])
	if is_equal_approx(current, _battle_ramp_target):
		return
	var next := move_toward(current, _battle_ramp_target, delta / (BATTLE_RISE_SECONDS if _battle_ramp_target > current else BATTLE_FALL_SECONDS))
	if set_runtime_input_value("battle_engaged", next):
		_sync_runtime_slider("BattleEngagedSlider", next)


func _sync_runtime_slider(slider_name: String, value: float) -> void:
	var slider := get_node_or_null("PreviewControls/RuntimeInputsRow/%s" % slider_name) as HSlider
	if slider != null:
		slider.set_value_no_signal(value)


# Mirrors the Game smoothing of boost_active (linear rise 0.08 s, fall 0.3 s).
func _advance_boost_ramp(delta: float) -> void:
	if _boost_ramp_target < 0.0 or not _runtime_input_values_by_name.has("boost_active"):
		return
	var current := float(_runtime_input_values_by_name["boost_active"])
	if is_equal_approx(current, _boost_ramp_target):
		return
	var step := delta / (BOOST_RISE_SECONDS if _boost_ramp_target > current else BOOST_FALL_SECONDS)
	var next := move_toward(current, _boost_ramp_target, step)
	if set_runtime_input_value("boost_active", next):
		var slider := get_node_or_null("PreviewControls/RuntimeInputsRow/BoostActiveSlider") as HSlider
		if slider != null:
			slider.set_value_no_signal(next)


func _configure_runtime_input_state() -> void:
	if _active_render_plan == null:
		_runtime_input_state = null
		return
	var program: RefCounted = _active_render_plan.runtime_modulation_program()
	if program == null or program.binding_count() == 0:
		_runtime_input_state = null
		return
	_runtime_input_state = VfxPreviewRuntimeInputStateModel.new(program)
	for slot in program.runtime_input_count():
		var input_name: String = program.runtime_input_name(slot)
		if input_name == "effect_radius" and not _runtime_input_values_by_name.has(input_name):
			_runtime_input_values_by_name[input_name] = PREVIEW_EFFECT_RADIUS_SOURCE_PX
		if _runtime_input_values_by_name.has(input_name):
			_runtime_input_state.set_slot(slot, clampf(float(_runtime_input_values_by_name[input_name]), program.runtime_input_minimum(slot), program.runtime_input_maximum(slot)))
		_runtime_input_values_by_name[input_name] = _runtime_input_state.value_at(slot)


func _update_runtime_input_controls() -> void:
	var row := get_node_or_null("PreviewControls/RuntimeInputsRow") as HBoxContainer
	var program: RefCounted = _active_render_plan.runtime_modulation_program() if _active_render_plan != null else null
	var visible: bool = row != null and program != null and program.binding_count() > 0 and _runtime_input_state != null
	if row != null:
		row.visible = visible
	for configuration in [["speed_normalized", "SpeedNormalizedLabel", "SpeedNormalizedSlider"], ["longitudinal_load", "LongitudinalLoadLabel", "LongitudinalLoadSlider"], ["turn_rate_normalized", "TurnRateLabel", "TurnRateSlider"], ["boost_active", "BoostActiveLabel", "BoostActiveSlider"], ["defense_impact", "DefenseImpactLabel", "DefenseImpactSlider"], ["drift_active", "DriftActiveLabel", "DriftActiveSlider"], ["battle_engaged", "BattleEngagedLabel", "BattleEngagedSlider"], ["brake_active", "BrakeActiveLabel", "BrakeActiveSlider"], ["effect_radius", "EffectRadiusLabel", "EffectRadiusSlider"]]:
		var input_name := str(configuration[0])
		var slot: int = program.runtime_input_slot(input_name) if visible else -1
		var label := get_node_or_null("PreviewControls/RuntimeInputsRow/%s" % str(configuration[1])) as Control
		var slider := get_node_or_null("PreviewControls/RuntimeInputsRow/%s" % str(configuration[2])) as HSlider
		if label != null:
			label.visible = slot >= 0
		if slider != null:
			slider.visible = slot >= 0
			if slot >= 0:
				slider.set_value_no_signal(_runtime_input_state.value_at(slot))


func _rebuild_track_scales() -> void:
	var track_select := get_node_or_null("PreviewControls/DisplayRow/TrackScaleSelect") as OptionButton
	if track_select == null:
		return
	track_select.clear()
	var track_scales: Variant = _shared_state.game_scale_contract().get("track_scales", [])
	if track_scales is Array:
		for track_scale in track_scales:
			track_select.add_item("%.2f - Default" % float(track_scale) if is_equal_approx(float(track_scale), 1.0) else "%.2f" % float(track_scale))
			track_select.set_item_metadata(track_select.item_count - 1, float(track_scale))
	if not track_select.item_selected.is_connected(_on_track_scale_changed):
		track_select.item_selected.connect(_on_track_scale_changed)


func _rebuild_anchor_controls() -> void:
	var anchor_select := _anchor_select()
	if anchor_select == null:
		return
	var previous: String = str(anchor_select.get_selected_metadata()) if anchor_select.selected >= 0 else ""
	anchor_select.clear()
	if _profile_session == null:
		_set_profile_controls_enabled(false)
		return
	var anchors: Variant = _profile_session.working_copy().get("anchors")
	if not anchors is Dictionary:
		_set_profile_controls_enabled(false)
		return
	for anchor_name in anchors:
		anchor_select.add_item(str(anchor_name))
		anchor_select.set_item_metadata(anchor_select.item_count - 1, str(anchor_name))
	var selected_anchor: String = previous if anchors.has(previous) else str(anchors.keys()[0]) if not anchors.is_empty() else ""
	_select_profile_anchor(selected_anchor)
	_set_profile_controls_enabled(not selected_anchor.is_empty())


func _rebuild_profile_select() -> void:
	var profile_select := _profile_select()
	if profile_select == null:
		return
	var selected_path: String = _profile_session.source_path() if _profile_session != null else ""
	profile_select.clear()
	var paths: Array = _profile_documents_by_path.keys()
	paths.sort()
	for profile_path_variant in paths:
		var profile_path: String = str(profile_path_variant)
		var document: RefCounted = _profile_documents_by_path[profile_path]
		var data: Dictionary = document.data()
		profile_select.add_item("%s (%s)" % [str(data.get("display_name", "Vehicle")), str(data.get("category", ""))])
		profile_select.set_item_metadata(profile_select.item_count - 1, profile_path)
	if profile_select.item_count == 0:
		profile_select.disabled = true
		return
	profile_select.disabled = false
	var target_path: String = selected_path if _profile_documents_by_path.has(selected_path) else str(profile_select.get_item_metadata(0))
	_select_profile_path(target_path)


func _on_profile_select_changed(index: int) -> void:
	var profile_select := _profile_select()
	if profile_select != null:
		_select_profile_path(str(profile_select.get_item_metadata(index)))


func _select_profile_path(profile_path: String) -> void:
	if not _profile_documents_by_path.has(profile_path) or _profile_repository == null:
		return
	if _profile_session != null and _profile_session.source_path() != profile_path and _profile_session.is_dirty():
		_select_profile_option(_profile_session.source_path())
		return
	if _profile_session == null or _profile_session.source_path() != profile_path:
		_profile_session = VfxVehicleProfileEditSessionModel.new(_profile_repository)
		_profile_session.open_document(_profile_documents_by_path[profile_path])
	_shared_state.set_profile_data(_profile_session.working_copy())
	_select_profile_option(profile_path)
	_rebuild_anchor_controls()
	_request_edit_scroll_center()
	_rebuild_render_runtime()


func _select_profile_option(profile_path: String) -> void:
	var profile_select := _profile_select()
	if profile_select == null:
		return
	for index in profile_select.item_count:
		if str(profile_select.get_item_metadata(index)) == profile_path:
			profile_select.select(index)
			return


func _on_track_scale_changed(index: int) -> void:
	var track_select := get_node_or_null("PreviewControls/DisplayRow/TrackScaleSelect") as OptionButton
	if track_select != null:
		_shared_state.set_track_scale(float(track_select.get_item_metadata(index)))
		_rebuild_render_runtime()


func _on_show_anchors_toggled(show_anchors: bool) -> void:
	_shared_state.set_show_anchors(show_anchors)


func _on_anchor_select_changed(index: int) -> void:
	var anchor_select := _anchor_select()
	if anchor_select != null:
		_select_profile_anchor(str(anchor_select.get_item_metadata(index)))


func _on_canvas_anchor_selected(anchor_name: String) -> void:
	_select_profile_anchor(anchor_name)


func _on_canvas_anchor_dragged(anchor_name: String, source_position: Vector2) -> void:
	if _profile_session != null and _profile_session.set_anchor(anchor_name, source_position):
		_shared_state.set_profile_data(_profile_session.working_copy())
		_select_profile_anchor(anchor_name)
		_rebuild_render_runtime()


func _on_anchor_numeric_changed(_value: float) -> void:
	if _profile_session == null:
		return
	var anchor_name: String = _selected_anchor_name()
	var anchor_x := _anchor_x()
	var anchor_y := _anchor_y()
	if anchor_name.is_empty() or anchor_x == null or anchor_y == null:
		return
	if _profile_session.set_anchor(anchor_name, Vector2(anchor_x.value, anchor_y.value)):
		_shared_state.set_profile_data(_profile_session.working_copy())
		_rebuild_render_runtime()


func _on_save_profile_pressed() -> void:
	if _profile_session != null:
		_profile_session.save()
		_shared_state.set_profile_data(_profile_session.working_copy())
		_rebuild_render_runtime()


func _on_revert_profile_pressed() -> void:
	if _profile_session != null:
		_profile_session.revert()
		_shared_state.set_profile_data(_profile_session.working_copy())
		_rebuild_anchor_controls()
		_rebuild_render_runtime()


func _select_profile_anchor(anchor_name: String) -> void:
	if anchor_name.is_empty() or _profile_session == null:
		return
	var anchors: Variant = _profile_session.working_copy().get("anchors")
	if not anchors is Dictionary or not anchors.has(anchor_name):
		return
	var anchor_select: OptionButton = _anchor_select()
	for index in anchor_select.item_count:
		if str(anchor_select.get_item_metadata(index)) == anchor_name:
			anchor_select.select(index)
			break
	var coordinate: Array = anchors[anchor_name]
	_anchor_x().set_value_no_signal(float(coordinate[0]))
	_anchor_y().set_value_no_signal(float(coordinate[1]))
	_shared_state.set_selected_profile_anchor(anchor_name)


func _selected_anchor_name() -> String:
	var anchor_select := _anchor_select()
	return str(anchor_select.get_selected_metadata()) if anchor_select != null and anchor_select.selected >= 0 else ""


func _set_profile_controls_enabled(enabled: bool) -> void:
	for control in [_anchor_select(), _anchor_x(), _anchor_y(), get_node_or_null("PreviewControls/ProfileEditRow/SaveProfile"), get_node_or_null("PreviewControls/ProfileEditRow/RevertProfile")]:
		if control is SpinBox:
			control.editable = enabled
		elif control is OptionButton or control is BaseButton:
			control.disabled = not enabled


func _anchor_select() -> OptionButton:
	return get_node_or_null("PreviewControls/ProfileEditRow/AnchorSelect") as OptionButton


func _profile_select() -> OptionButton:
	return get_node_or_null("PreviewControls/DisplayRow/ProfileSelect") as OptionButton


func _anchor_x() -> SpinBox:
	return get_node_or_null("PreviewControls/ProfileEditRow/AnchorX") as SpinBox


func _anchor_y() -> SpinBox:
	return get_node_or_null("PreviewControls/ProfileEditRow/AnchorY") as SpinBox


func _edit_canvas() -> Control:
	return get_node_or_null("PreviewSurface/EditScroll/EditCanvas") as Control


func _request_edit_scroll_center() -> void:
	var edit_canvas: Control = _edit_canvas()
	if edit_canvas != null:
		edit_canvas.request_scroll_center()


func _game_canvas() -> Control:
	return get_node_or_null("PreviewSurface/GameSizeInset/GameInsetContents/GameCanvas") as Control


func _ensure_equipment_ui() -> void:
	var controls := get_node_or_null("PreviewControls") as VBoxContainer
	if controls == null or controls.get_node_or_null("EquipmentRow") != null:
		return
	var row := HBoxContainer.new()
	row.name = "EquipmentRow"
	controls.add_child(row)
	var toggle := CheckBox.new()
	toggle.name = "ShowEquipment"
	toggle.text = "SPECIAL EQUIPMENT"
	toggle.button_pressed = _equipment_enabled
	toggle.toggled.connect(func(enabled: bool) -> void: _equipment_enabled = enabled)
	row.add_child(toggle)
	var mark_select := OptionButton.new()
	mark_select.name = "EquipmentMarkSelect"
	mark_select.item_selected.connect(func(index: int) -> void: _equipment_mark_id = mark_select.get_item_text(index))
	row.add_child(mark_select)
	var status := Label.new()
	status.name = "EquipmentStatus"
	row.add_child(status)
	_refresh_equipment_ui()


func _equipment_type() -> String:
	if _active_render_plan == null:
		return ""
	if _equipment_catalog == null:
		_equipment_catalog = VfxPreviewEquipmentCatalogModel.new()
	return _equipment_catalog.equipment_type_for_preset(_active_render_plan.preset_id())


func _equipment_matches_profile(equipment_type: String) -> bool:
	var category := str(_equipment_catalog.entry(equipment_type).get("vehicle_category", ""))
	return category.is_empty() or str(_shared_state.profile_data().get("profile_id", "")) == category


func _refresh_equipment_ui() -> void:
	var row := get_node_or_null("PreviewControls/EquipmentRow") as HBoxContainer
	if row == null:
		return
	var equipment_type := _equipment_type()
	row.visible = not equipment_type.is_empty()
	if equipment_type.is_empty():
		return
	var mark_select := row.get_node("EquipmentMarkSelect") as OptionButton
	var marks: Array[String] = _equipment_catalog.marks(equipment_type)
	mark_select.clear()
	for mark_id in marks:
		mark_select.add_item(mark_id)
	if not marks.has(_equipment_mark_id) and not marks.is_empty():
		_equipment_mark_id = marks[0]
	mark_select.select(marks.find(_equipment_mark_id))
	var status := row.get_node("EquipmentStatus") as Label
	status.text = equipment_type if _equipment_matches_profile(equipment_type) else "%s: %s only" % [equipment_type, str(_equipment_catalog.entry(equipment_type).get("vehicle_category", ""))]


# Game: equipment DEPLOYING plays the deploy frames for deploy_duration_seconds before
# VFX START, which begins when the equipment turns ACTIVE. Each auto playback run of an
# equipment preset therefore holds the VFX while the deploy frames play, then restarts
# it at ACTIVE. Super Booster starts its VFX with DEPLOYING, so it has no pre-roll.
# Returns true while the pre-roll holds the VFX playback.
func _advance_equipment_deploy_preroll(delta: float) -> bool:
	if _playback == null:
		_equipment_deploy_elapsed = -1.0
		return false
	if _playback != _equipment_deploy_playback or _playback.generation() != _equipment_deploy_generation:
		_equipment_deploy_playback = _playback
		_equipment_deploy_generation = _playback.generation()
		_equipment_deploy_elapsed = 0.0 if _equipment_deploy_preroll_applies() else -1.0
		if _equipment_deploy_elapsed >= 0.0:
			_render_runtime.clear()
			_present_render_packets()
		return _equipment_deploy_elapsed >= 0.0
	if _equipment_deploy_elapsed < 0.0:
		return false
	if _playback.state_name() == "PAUSED" and _equipment_deploy_preroll_applies():
		return true
	_equipment_deploy_elapsed += delta
	var deploy_duration := float(_equipment_catalog.entry(_equipment_type()).get("deploy_duration_seconds", 0.5))
	if _equipment_deploy_elapsed < deploy_duration and _equipment_deploy_preroll_applies():
		return true
	_equipment_deploy_elapsed = -1.0
	_playback.restart(_frame_context())
	_equipment_deploy_generation = _playback.generation()
	_present_render_packets()
	return true


func _equipment_deploy_preroll_applies() -> bool:
	var equipment_type := _equipment_type()
	return _equipment_enabled \
		and not equipment_type.is_empty() \
		and _playback != null \
		and _auto_playback_enabled() \
		and _playback.active_phase_name() in ["start", "loop"] \
		and _equipment_matches_profile(equipment_type) \
		and not _equipment_catalog.vfx_starts_at_deploy(equipment_type) \
		and not _equipment_catalog.frames(equipment_type, _equipment_mark_id, VfxPreviewEquipmentCatalogModel.PHASE_DEPLOY).is_empty()


# Game: VFX START begins when the equipment turns ACTIVE (Super Booster: when it starts
# DEPLOYING, so its charge-up runs during deploy and the burst lands on ACTIVE); VFX END
# runs with RETRACT, which keeps playing after the VFX itself has drained.
func _update_equipment_visual(delta: float) -> void:
	var texture: Texture2D = null
	var equipment_type := _equipment_type()
	if _equipment_enabled and not equipment_type.is_empty() and _playback != null and _equipment_matches_profile(equipment_type):
		var phase: String = _playback.active_phase_name()
		var state: String = _playback.state_name()
		if _equipment_deploy_elapsed >= 0.0:
			_equipment_retract_elapsed = -1.0
			texture = _equipment_catalog.resolve_frame(equipment_type, _equipment_mark_id, VfxPreviewEquipmentCatalogModel.PHASE_DEPLOY, _equipment_deploy_elapsed)
		elif (phase == "start" or phase == "loop") and state != "DRAINING" and state != "TERMINATED":
			_equipment_retract_elapsed = -1.0
			if phase == "start" and _equipment_catalog.vfx_starts_at_deploy(equipment_type):
				texture = _equipment_catalog.resolve_frame(equipment_type, _equipment_mark_id, VfxPreviewEquipmentCatalogModel.PHASE_DEPLOY, _playback.simulation_time())
			else:
				var active_elapsed: float = _playback.simulation_time()
				if _equipment_catalog.vfx_starts_at_deploy(equipment_type):
					active_elapsed -= float(_equipment_catalog.entry(equipment_type).get("deploy_duration_seconds", 0.5))
				texture = _equipment_catalog.resolve_frame(equipment_type, _equipment_mark_id, VfxPreviewEquipmentCatalogModel.PHASE_ACTIVE, active_elapsed)
		elif state != "IDLE":
			if _equipment_retract_elapsed < 0.0:
				_equipment_retract_elapsed = 0.0
			elif state != "PAUSED":
				_equipment_retract_elapsed += delta
			texture = _equipment_catalog.resolve_frame(equipment_type, _equipment_mark_id, VfxPreviewEquipmentCatalogModel.PHASE_RETRACT, _equipment_retract_elapsed)
	for canvas in [_edit_canvas(), _game_canvas()]:
		if canvas == null or not canvas.has_method("set_equipment_visual"):
			continue
		if texture == null:
			canvas.set_equipment_visual(null, Vector2.ZERO, 1.0, false)
			continue
		var placement: Dictionary = _equipment_catalog.placement(equipment_type, Vector2(canvas.reference_size()), Vector2(texture.get_size()))
		canvas.set_equipment_visual(texture, placement["anchor_position"], float(placement["equipment_scale"]), placement["visual_layer"] == "overlay")
