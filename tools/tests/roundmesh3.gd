extends Node
# 동그라미 고치기 마을 공통 (2026-12-02): 바구니 속 감·오이·떡·물고기·나물, 감나무 감, 텃밭 무·배추,
# 평상 감 바구니와 사발, 두레박, 허름한 초가 흙 자국이 한 덩어리 입체로 지어지고,
# 우물 긷기에서 길은 물만큼 물독이 차오르는지 (미니게임의 "왜"를 눈에 보이게)
var m
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("OK   " if ok else "FAIL ") + what)
func mesh_ok(mesh: Mesh) -> bool:
	return mesh != null and mesh.get_surface_count() > 0 and mesh.surface_get_array_len(0) > 100
func blob_count(n: Node) -> int:
	# 공(SphereMesh)을 찍어 붙인 멀티메시 개수
	var k := 0
	for mm in n.find_children("*", "MultiMeshInstance3D", true, false):
		if (mm as MultiMeshInstance3D).multimesh.mesh is SphereMesh:
			k += 1
	return k
func _ready() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	# 주인공을 이미 고른 저장으로 시작 (처음 켤 때 고르기 창이 뜨지 않게)
	var _hero_cf := ConfigFile.new()
	_hero_cf.set_value("ui", "hero", OS.get_environment("TEST_HERO") if OS.get_environment("TEST_HERO") != "" else "hero")
	_hero_cf.save("user://save.cfg")
	m = load("res://main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.0).timeout
	for f in ["cucumber_mesh", "garaetteok_mesh", "bowl_mesh", "durebak_mesh", "water_jar_mesh", "radish_mesh", "cabbage_mesh", "basket_mesh", "clay_patch_mesh"]:
		check(mesh_ok(m.call(f)), f)
	for k in ["gam", "cucumber", "tteok", "fish", "greens"]:
		var fb: Mesh = m.fruit_basket_mesh(k)
		check(mesh_ok(fb) and fb.surface_get_array_len(0) > m.basket_mesh().surface_get_array_len(0), "fruit basket " + k)
	check(m.basket_kind(Color(0.95, 0.55, 0.15)) == "gam" and m.basket_kind(Color(0.62, 0.68, 0.74)) == "fish" and m.basket_kind(Color(0, 0, 0, 0)) == "", "basket kinds")
	# 마을 전체에 공으로 만든 감·텃밭이 남아 있지 않아요 (감나무 감은 감 모양 멀티메시)
	check(m.persimmon_fruit_mi != null and blob_count(m.persimmon_fruit_mi) == 0 and m.persimmon_fruit_mi.get_child_count() == 2, "persimmon tree fruit are persimmon meshes")
	# 우물: 두레박과 물독
	var well: Node3D = m.job_spot("water")
	check(well.has_meta("jar") and well.has_meta("jar_water"), "well has water jar")
	check(not ((well.get_meta("bucket") as MeshInstance3D).mesh is CylinderMesh), "durebak is kit mesh")
	var lv0: float = well.get_meta("jar_level")
	m.start_job("water")
	await get_tree().create_timer(0.5).timeout
	check(float(well.get_meta("jar_level")) < 0.1, "jar emptied at game start")
	m.w["fill"] = 0.7
	await get_tree().create_timer(2.0).timeout
	var lv1: float = well.get_meta("jar_level")
	check(lv1 > 0.5, "jar fills with drawn water %.2f" % lv1)
	var wmi: MeshInstance3D = well.get_meta("jar_water")
	check(wmi.visible and wmi.position.y > 0.3, "water surface risen")
	m.w["fill"] = 1.0
	await get_tree().create_timer(2.5).timeout
	check(not m.mg_active if "mg_active" in m else true, "well game ended")
	await get_tree().create_timer(2.0).timeout
	check(float(well.get_meta("jar_level")) > 0.9, "jar stays full after job %.2f" % float(well.get_meta("jar_level")))
	print("lv0 %.2f" % lv0)
	print("DONE fails=%d" % fails)
	get_tree().quit()
