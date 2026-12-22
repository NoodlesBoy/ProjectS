class_name ContractGuard
extends RefCounted

## Guards M3 and M4 milestone contracts cleanly using ResourceLoader.exists().
## IMPORTANT: GutTest.pending() does NOT return, so callers MUST check the bool
## return value and immediately `return`!


static func require_resource(test_obj: GutTest, res_path: String, tag: String = "PENDING_M3") -> bool:
	if ResourceLoader.exists(res_path) or FileAccess.file_exists(res_path):
		return true
	test_obj.pending("%s: Missing deliverable %s" % [tag, res_path])
	return false


static func require_resources(test_obj: GutTest, paths: Array[String], tag: String = "PENDING_M3") -> bool:
	for p: String in paths:
		if not (ResourceLoader.exists(p) or FileAccess.file_exists(p)):
			test_obj.pending("%s: Missing deliverable %s" % [tag, p])
			return false
	return true


static func require_playable_generation(test_obj: GutTest, gen_id: String, tag: String = "PENDING_M3") -> bool:
	var gen: GenerationData = CampaignCatalog.get_generation(gen_id)
	if gen != null and gen.is_playable_in_build:
		return true
	test_obj.pending("%s: Generation '%s' not yet playable in build" % [tag, gen_id])
	return false


static func require_m4_pooling(test_obj: GutTest) -> bool:
	return require_resources(test_obj, [
		"res://systems/run/object_pool.gd",
		"res://systems/run/spatial_grid.gd"
	], "PENDING_M4")


static func require_m4_export(test_obj: GutTest) -> bool:
	return require_resource(test_obj, "res://export_presets.cfg", "PENDING_M4")
