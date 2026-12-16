extends RefCounted
# VFX batch 4-C (2026-12-16): the confirmed look of the talents whose effects were drawn anew. One row per preset:
# layers in START / LOOP / END, runtime inputs, number of textures. Pit Stop Ace, Rain Surfer, Rebound, Final Lap and
# Chain Bind keep their own test files.

const Pipeline = preload("res://src/app/vfx_preset_pipeline.gd")
const Export = preload("res://src/export/vfx_export_service.gd")
const AssetRegistry = preload("res://src/preview/rendering/vfx_preview_asset_registry.gd")
const AssetResolver = preload("res://src/preview/rendering/vfx_preview_asset_resolver.gd")
const PRESETS := {
	"talent.absolute_defense": [[5, 10, 5], ["defense_impact"]],
	"talent.energy_conversion": [[10, 13, 3], []],
	"talent.energy_conversion_release": [[2, 6, 1], []],
	"talent.engineer": [[8, 10, 5], ["boost_active"]],
	"talent.night_vision": [[5, 8, 3], []],
	"talent.photosynthesis": [[6, 9, 3], []],
	"talent.pit_stop_ace_launch": [[3, 0, 0], []],
	"talent.snow_boarder": [[5, 9, 3], []],
	"talent.underdog_revolt": [[6, 9, 3], []],
	"talent.wind_racer": [[6, 9, 3], []],
	"talent.zero_zone": [[5, 9, 4], ["intensity"]],
}
const CAR_HALF_WIDTH := 115.0 # source px


static func run(t: TestAssert) -> void:
	var presets := {}
	for id in PRESETS:
		var result: VfxResult = Pipeline.new().load_and_validate("res://presets/examples/%s.vfx.json" % id)
		t.expect_true(result.success, "%s is a valid preset" % id)
		if not result.success: return
		presets[id] = result.value.normalized_data
		_check_preset(t, id, presets[id])
	_check_identity(t, presets)


static func _check_preset(t: TestAssert, id: String, d: Dictionary) -> void:
	var expected: Array = PRESETS[id]
	var counts := ["start", "loop", "end"].map(func(phase: String) -> int: return d.phases[phase].layers.size())
	t.expect_true(d.lifecycle.mode == "START_LOOP_END" and counts == expected[0] and d.get("runtime_inputs", []) == expected[1],
		"%s keeps its confirmed %s layers and runtime inputs (%s)" % [id, str(expected[0]), str(counts)])
	# The Game ends LOOP whenever the talent ends, so nothing in LOOP may play only once.
	var steady: bool = d.phases.loop.layers.all(func(l: Dictionary) -> bool: return l.type != "PARTICLE" or l.parameters.emission_mode == "CONTINUOUS")
	t.expect_true(steady, "%s has a LOOP of any length" % id)
	var used := {}
	for phase in d.phases.values():
		for layer in phase.layers: used[layer.parameters.get("texture_asset_ref", layer.parameters.get("sprite_asset_ref"))] = true
	var resolver := AssetResolver.new(AssetRegistry.new())
	var drawn: bool = used.keys().all(func(asset_id) -> bool:
		var asset: VfxResult = resolver.resolve(str(asset_id))
		return asset.success and not asset.value.get("is_fallback", true) and asset.value.get("texture") is Texture2D)
	t.expect_true(drawn, "%s draws only real textures" % id)
	var plan: VfxResult = Export.new().validate_saved_source("res://presets/examples/%s.vfx.json" % id)
	var ids: Array = plan.value.manifest_data().asset_dependencies.map(func(entry: Dictionary) -> String: return str(entry.logical_id)) if plan.success else []
	var wanted := used.keys()
	ids.sort()
	wanted.sort()
	t.expect_true(plan.success and ids == wanted, "%s compiles to a package with exactly the textures it draws" % id)


## What tells the talents apart (docs: batch 4-C design, "movement" table).
static func _check_identity(t: TestAssert, presets: Dictionary) -> void:
	var defense: Array = presets["talent.absolute_defense"].phases.loop.layers
	t.expect_true(defense.all(func(l: Dictionary) -> bool:
		if not str(l.id).begins_with("loop.wall_"): return true
		var x := float(l.transform.offset[0])
		return absf(x) > CAR_HALF_WIDTH and (x < 0.0) == str(l.id).begins_with("loop.wall_l")), "Absolute Defense walls stand outside the car, one on each side")
	var energy: Array = presets["talent.energy_conversion"].phases.loop.layers
	t.expect_true(energy.filter(func(l: Dictionary) -> bool: return str(l.id).begins_with("loop.in_")).size() == 6, "Energy Conversion draws light in from six directions")
	var engineer: Dictionary = presets["talent.engineer"].phases
	var bracket := func(l: Dictionary) -> bool: return str(l.id).contains("bracket")
	t.expect_true(engineer.start.layers.filter(bracket).size() == 4 and engineer.loop.layers.filter(bracket).is_empty() and engineer.end.layers.filter(bracket).size() == 4 \
		and engineer.loop.layers.filter(func(l: Dictionary) -> bool: return str(l.id).begins_with("loop.circuit_") and l.render_plane == "OVER_VEHICLE").size() == 3,
		"Engineer shows the corner brackets only at both ends and three circuit parts over the car between them")
	var snow: Array = presets["talent.snow_boarder"].phases.loop.layers
	t.expect_true(snow.filter(func(l: Dictionary) -> bool: return l.id in ["loop.track_l", "loop.track_r", "loop.shade"] and l.get("space_mode") == "VEHICLE_FOLLOW_WORLD_TRAIL").size() == 3 \
		and snow.any(func(l: Dictionary) -> bool: return l.id == "loop.shade" and l.blend_mode == "ALPHA"), "Snow Boarder leaves ice tracks on the road with a dark shade under them (white snow)")
	var launch: Array = presets["talent.pit_stop_ace_launch"].phases.start.layers
	t.expect_true(launch.all(func(l: Dictionary) -> bool: return l.parameters.emission_mode == "BURST"), "Pit Stop Ace launch plays once")
