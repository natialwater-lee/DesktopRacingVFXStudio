extends RefCounted

const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")
const VfxPresetCodecModel := preload("res://src/model/vfx_preset_codec.gd")
const VfxRuleCatalogModel := preload("res://src/model/vfx_rule_catalog.gd")
const VfxSchemaRegistryModel := preload("res://src/model/vfx_schema_registry.gd")
const VfxPreviewAssetRegistryModel := preload("res://src/preview/rendering/vfx_preview_asset_registry.gd")
const VfxPreviewAssetResolverModel := preload("res://src/preview/rendering/vfx_preview_asset_resolver.gd")
const VfxPreviewRenderPlanBuilderModel := preload("res://src/preview/rendering/vfx_preview_render_plan_builder.gd")
const VfxPreviewRenderRuntimeModel := preload("res://src/preview/rendering/vfx_preview_render_runtime.gd")
const VfxPreviewRendererFactoryModel := preload("res://src/preview/rendering/vfx_preview_renderer_factory.gd")

# Fan hubs of the Game equipment sprite: 256px frame x (512 / 256) x runtime scale 1.25.
const FANS := {"l": Vector2(-187.5, 0.0), "r": Vector2(187.5, 0.0)}
# Batch 4-B: the downwash hits the road. Short air ripples run out right under each fan; nothing stays behind.


static func run(tests: TestAssert) -> void:
	var phases: Dictionary = _data().get("phases", {})
	var placed := not phases.is_empty()
	for phase_name in ["start", "loop", "end"]:
		for layer in phases.get(phase_name, {}).get("layers", []):
			var side := str(layer.id).right(2)
			if side in ["_l", "_r"]:
				placed = placed and _vector(layer.transform.offset) == FANS[side.right(1)]
			placed = placed and layer.anchors == ["CENTER"]
	tests.expect_true(placed and is_equal_approx(float(phases.start.duration_seconds), 0.5), "Every Rotor Lift fan layer sits on its Game fan hub and START lasts the 0.5 s in which the rotors unfold")
	var plan_result := VfxPreviewRenderPlanBuilderModel.new(_registry()).build(_data())
	var runtime := _runtime(plan_result.value) if plan_result.success else null
	var fewest := 99
	var widest := 0.0
	if runtime != null:
		runtime.activate_phase("loop", {"preview_time": 0.0})
		for tick in 120:
			runtime.advance(1.0 / 60.0, {"preview_time": (tick + 1) / 60.0})
			if tick >= 60:
				var rings := _packets(runtime.draw_packets(), "loop.ring_l") + _packets(runtime.draw_packets(), "loop.soft_l")
				fewest = mini(fewest, rings.size())
	for layer in phases.get("loop", {}).get("layers", []):
		if layer.type == "PARTICLE":
			placed = placed and layer.get("space_mode", "VEHICLE_LOCAL") == "VEHICLE_LOCAL"
			widest = maxf(widest, float(layer.parameters.emission_rate_per_second))
	tests.expect_true(placed, "Rotor Lift leaves nothing on the road behind the car")
	tests.expect_true(fewest >= 2 and widest < 8.0, "At least two air ripples per fan are always on their way out, released under 8 a second (got %d, %.1f)" % [fewest, widest])


static func _data() -> Dictionary:
	var document := VfxPresetPipelineModel.new().load_and_validate("res://presets/examples/equipment.rotor_lift.downwash.vfx.json")
	return document.value.normalized_data if document.success else {}


static func _runtime(plan: RefCounted) -> RefCounted:
	return VfxPreviewRenderRuntimeModel.new(plan, {"anchors": {"CENTER": [0.0, 0.0]}}, _registry(), VfxPreviewRendererFactoryModel.new(), VfxPreviewAssetResolverModel.new(VfxPreviewAssetRegistryModel.new()))


static func _registry() -> RefCounted:
	var registry := VfxSchemaRegistryModel.new(VfxPresetCodecModel.new(), VfxRuleCatalogModel.new())
	registry.load("res://schemas/vfx_schema_v1.json")
	return registry


static func _vector(value: Variant) -> Vector2:
	if value is Array and value.size() == 2:
		return Vector2(float(value[0]), float(value[1]))
	return Vector2.INF


static func _packets(packets: Array, layer_id: String) -> Array:
	return packets.filter(func(packet: Variant) -> bool: return packet is Dictionary and packet.get("layer_id") == layer_id)
