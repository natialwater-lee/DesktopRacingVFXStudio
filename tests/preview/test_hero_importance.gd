extends RefCounted

# HERO importance (VFX batch 1, 2026-12-13): a player-car-only Layer. Schema accepts it, HIGH LOD keeps it, "NPC로 보기"
# hides it, and the Export manifest summary lists HERO only when a Layer uses it (existing packages stay byte-identical).

const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")
const VfxPresetCodecModel := preload("res://src/model/vfx_preset_codec.gd")
const VfxRuleCatalogModel := preload("res://src/model/vfx_rule_catalog.gd")
const VfxSchemaRegistryModel := preload("res://src/model/vfx_schema_registry.gd")
const VfxPreviewRenderPlanBuilderModel := preload("res://src/preview/rendering/vfx_preview_render_plan_builder.gd")
const VfxPreviewLodFilterModel := preload("res://src/performance/vfx_preview_lod_filter.gd")
const VfxPerformancePolicyModel := preload("res://src/performance/vfx_performance_policy.gd")
const VfxExportRequirementDeriverModel := preload("res://src/export/vfx_export_requirement_deriver.gd")

const FIXTURE := "res://tests/fixtures/presets/utility.runtime_modulation_fixture.vfx.json"
const HERO_LAYER := "one.shot.lod.extra"


static func run(tests: TestAssert) -> void:
	var registry := _registry()
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	tests.expect_true(raw is Dictionary, "HERO fixture source decodes")
	if not raw is Dictionary:
		return
	var plain_doc: VfxResult = VfxPresetPipelineModel.new().build_document_from_value(raw.duplicate(true))
	var hero_raw: Dictionary = raw.duplicate(true)
	for layer in hero_raw["phases"]["one_shot"]["layers"]:
		if layer["id"] == HERO_LAYER:
			layer["importance"] = "HERO"
	var hero_doc: VfxResult = VfxPresetPipelineModel.new().build_document_from_value(hero_raw)
	tests.expect_true(plain_doc.success and hero_doc.success, "Schema accepts a HERO Layer next to CORE Layers")
	if not plain_doc.success or not hero_doc.success:
		return
	var deriver := VfxExportRequirementDeriverModel.new(registry)
	var plain_req: VfxResult = deriver.derive(plain_doc.value)
	var hero_req: VfxResult = deriver.derive(hero_doc.value)
	tests.expect_true(plain_req.success and not plain_req.value["importance_summary"].has("HERO"), "a package without HERO keeps the old CORE/DETAIL/EXTRA summary keys")
	tests.expect_true(hero_req.success and hero_req.value["importance_summary"] == {"CORE": 2, "DETAIL": 0, "EXTRA": 0, "HERO": 1}, "a HERO Layer is counted in the summary")
	var plan_result: VfxResult = VfxPreviewRenderPlanBuilderModel.new(registry).build(hero_doc.value.normalized_data)
	tests.expect_true(plan_result.success, "HERO preset builds a Preview plan")
	if not plan_result.success:
		return
	var policy: VfxResult = VfxPerformancePolicyModel.new().load(registry)
	tests.expect_true(policy.success, "Performance Policy loads with HERO in HIGH")
	if not policy.success:
		return
	var high: VfxResult = VfxPreviewLodFilterModel.new().filter(plan_result.value, "HIGH", policy.value)
	var medium: VfxResult = VfxPreviewLodFilterModel.new().filter(plan_result.value, "MEDIUM", policy.value)
	tests.expect_true(high.success and _layer_ids(high.value).has(HERO_LAYER), "HIGH LOD (the player's view) keeps the HERO Layer")
	tests.expect_true(medium.success and not _layer_ids(medium.value).has(HERO_LAYER), "MEDIUM LOD drops the HERO Layer")
	var as_npc: RefCounted = VfxPreviewLodFilterModel.new().without_importances(high.value, ["HERO"])
	tests.expect_true(_layer_ids(as_npc) == ["one.shot.left.core", "one.shot.right.core"], "NPC view hides only the HERO Layer")
	tests.expect_true(as_npc.runtime_modulation_program().binding_count() < high.value.runtime_modulation_program().binding_count(), "NPC view drops the HERO Layer's modulation bindings too")


static func _layer_ids(plan: RefCounted) -> Array:
	var ids: Array = []
	for phase in plan.phase_plans():
		for spec in phase.layer_specs():
			ids.append(spec.layer_id())
	return ids


static func _registry() -> RefCounted:
	var registry := VfxSchemaRegistryModel.new(VfxPresetCodecModel.new(), VfxRuleCatalogModel.new())
	registry.load("res://schemas/vfx_schema_v1.json")
	return registry
