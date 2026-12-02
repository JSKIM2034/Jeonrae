extends Node
# 동그라미 고치기 흥부네 2 (2026-12-01): 감·까치·바구니, 흙 반죽·흙손, 물꼬 흙더미, 쌀가마니·금은보화,
# 도끼 녹, 산신령 연못 풀이 한 덩어리 입체로 지어지고, 미니게임이 그대로 돌아가는지
var m
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("OK   " if ok else "FAIL ") + what)
func mesh_ok(mesh: Mesh) -> bool:
	return mesh != null and mesh.get_surface_count() > 0 and mesh.surface_get_array_len(0) > 100
func no_multimesh(n: Node) -> bool:
	return n.find_children("*", "MultiMeshInstance3D", true, false).is_empty()
func _ready() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	# 주인공을 이미 고른 저장으로 시작 (처음 켤 때 고르기 창이 뜨지 않게)
	var _hero_cf := ConfigFile.new()
	_hero_cf.set_value("ui", "hero", OS.get_environment("TEST_HERO") if OS.get_environment("TEST_HERO") != "" else "hero")
	_hero_cf.save("user://save.cfg")
	m = load("res://main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.0).timeout
	for f in ["persimmon_body_mesh", "persimmon_cap_mesh", "magpie_mesh", "basket_mesh", "clay_patch_mesh", "trowel_mesh", "dirt_pile_mesh", "gamani_mesh", "rice_heap_mesh", "treasure_heap_mesh", "axe_rust_mesh"]:
		check(mesh_ok(m.call(f)), f)
	check(mesh_ok(m.ingot_mesh(Color(0.9, 0.9, 0.9))), "ingot_mesh")
	# 감 따기: 감이 색을 바꾸며 익고, 바구니·까치가 새 모양
	m.start_job("gam")
	await get_tree().create_timer(0.3).timeout
	var fruits: Array = m.w["fruits"]
	check(fruits.size() > 5, "gam fruits %d" % fruits.size())
	var f0: Node3D = fruits[0]["node"]
	check(f0.has_meta("tint") and no_multimesh(f0), "fruit is kit mesh with tint")
	m.gam_color(f0, 1.0)
	var tint: Color = (f0.get_meta("tint") as StandardMaterial3D).albedo_color
	check(tint.r > 0.8 and tint.g < 0.5, "ripe tint is red-orange")
	check(no_multimesh(m.w["basket"]) and no_multimesh(m.w["bird"]), "basket and magpie are kit meshes")
	for k in m.w["kkachi"]:
		check(no_multimesh(k), "kkachi fruit kit mesh")
	# 익은 감 하나를 따서 바구니에 담기
	var f: Dictionary = fruits[0]
	f["state"] = "ripe"
	f["t"] = 3.0
	(f["node"] as Node3D).visible = true
	m.gam_pick(0)
	await get_tree().create_timer(1.0).timeout
	check(int(m.w["in_basket"]) >= 1, "picked persimmon lands in basket")
	m.end_game(false)
	await get_tree().create_timer(1.5).timeout
	# 독 고치기
	var v: Dictionary = m.villagers["ong"]
	m.start_game(v["game"], v["cfg"], Callable())
	await get_tree().create_timer(0.5).timeout
	check(no_multimesh(m.w["patch"]) and no_multimesh(m.w["trowel"]), "clay patch and trowel are kit meshes")
	m.end_game(false)
	await get_tree().create_timer(1.5).timeout
	# 물꼬
	v = m.villagers["park"]
	m.start_game(v["game"], v["cfg"], Callable())
	await get_tree().create_timer(0.5).timeout
	check(no_multimesh(m.w["pile"]), "ditch dirt pile is kit mesh")
	# 물꼬 (2026-12-01 사용자 요청): 둥근 삽, 깊어지는 도랑, 낮아지는 흙더미 (물은 2단계 용두레에서)
	check(m.tool_node != null and no_multimesh(m.tool_node) and m.tool_node.find_children("*", "MeshInstance3D", true, false).size() == 1, "shovel is one kit mesh")
	m.mg_progress = 0.9
	await get_tree().create_timer(0.3).timeout
	check(float(m.w["trench_d"]) > 0.8, "trench dug deeper")
	check((m.w["plug"] as Node3D).scale.y < 0.1, "plug lowered")
	check(not m.ditch_plug.visible and not m.ditch_open.visible, "village ditch hidden during game")
	m.end_game(false)
	await get_tree().create_timer(1.5).timeout
	check(m.ditch_plug.visible and not m.ditch_open.visible, "plug back after failed game")
	m.mischief["park"] = 2
	m.update_ditch_spot()
	check(not m.ditch_plug.visible and m.ditch_open.visible, "opened ditch after done")
	check(mesh_ok(m.paddy_bank_mesh(3.0, 3.0)), "rounded paddy bank")
	# 박 속 보물
	for order in 3:
		m.spawn_treasure(order, Vector3(order * 4.0, 0, 30))
	await get_tree().create_timer(0.5).timeout
	var piles := 0
	for c in m.get_children():
		if c is Node3D and absf((c as Node3D).position.z - 30.0) < 0.01:
			piles += 1
			if (c as Node3D).position.x != 4.0:
				check(no_multimesh(c), "treasure pile %d has no blobs" % int((c as Node3D).position.x / 4.0))
	check(piles == 3, "three treasure piles")
	# 도끼
	var ax: Node3D = m.make_axe_model("iron")
	check(no_multimesh(ax), "iron axe rust is kit mesh")
	print("DONE fails=%d" % fails)
	get_tree().quit()
