extends Node
# 동그라미 고치기 흥부네 1 (2026-11-30): 박·호박·둥지·연못 풀·찌가 한 덩어리 입체로 지어지는지,
# 박 타기 톱이 박 꼭대기에 올라가는지
var m
func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
func mesh_ok(mesh: Mesh) -> bool:
	return mesh != null and mesh.get_surface_count() > 0 and mesh.surface_get_array_len(0) > 300
func _ready() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	# 주인공을 이미 고른 저장으로 시작 (처음 켤 때 고르기 창이 뜨지 않게)
	var _hero_cf := ConfigFile.new()
	_hero_cf.set_value("ui", "hero", OS.get_environment("TEST_HERO") if OS.get_environment("TEST_HERO") != "" else "hero")
	_hero_cf.save("user://save.cfg")
	m = load("res://main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.0).timeout
	var g: Node3D = null
	for t in m.things:
		if t["kind"] == "gourd":
			g = t["node"]
	var gm: MeshInstance3D = null
	for c in g.get_children():
		if c is MeshInstance3D:
			gm = c
	check(gm != null and mesh_ok(gm.mesh), "gourd is one kit mesh")
	var top: float = (gm.transform * (gm.get_aabb().position + gm.get_aabb().size)).y
	check(top > 1.9 and top < 2.6, "gourd top height %.2f" % top)
	check(mesh_ok(m.pumpkin_mesh()), "pumpkin mesh")
	check(mesh_ok(m.nest_mesh()), "nest mesh")
	check(mesh_ok(m.bobber_mesh()), "bobber mesh")
	check(mesh_ok(m.gourd_mesh(Color(0.6, 0.68, 0.4))), "nolbu gourd mesh")
	m.start_fishing3d()
	await get_tree().create_timer(0.5).timeout
	var bob: Node3D = m.w["bobber"]
	check(bob.get_child_count() == 1 and (bob.get_child(0) as MeshInstance3D).mesh == m.bobber_mesh(), "fishing bobber uses new float")
	print("DONE")
	get_tree().quit()
