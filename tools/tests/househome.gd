extends Node
# 내 집 고치기 1단계 (2026-12-02, docs/house_plan.md): 흥부네 재료 자리(볏짚·진흙), 다른 마을 다녀오면 다시 참,
# 목수 영감, 재료·엽전·이야기 조각을 다 모으면 목수 놀이 뒤 고친 초가, 고운 방, 저장 뒤 다시 켜도 그대로
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("OK   " if ok else "FAIL ") + what)
func load_scene(path: String) -> Node:
	var m = load(path).instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.5).timeout
	return m
func all_things_valid(m) -> bool:
	for t in m.things:
		if not is_instance_valid(t["node"]):
			return false
	return true
func _ready() -> void:
	var sp := ProjectSettings.globalize_path("user://save.cfg")
	DirAccess.remove_absolute(sp)
	var cf := ConfigFile.new()
	cf.set_value("ui", "hero", "hero")
	cf.save(sp)
	# 1) 흥부네: 볏짚 가리
	var m = await load_scene("res://main.tscn")
	var straw: Dictionary = {}
	var clay: Dictionary = {}
	for t in m.things:
		if t["kind"] == "mat":
			if t["id"] == "straw":
				straw = t
			elif t["id"] == "clay":
				clay = t
	check(not straw.is_empty() and not clay.is_empty(), "ch1 has straw and clay spots")
	check(m.mat_ready("straw") and m.action_text(straw).find(m.MATS["straw"]) >= 0, "straw spot ready with gather text")
	m.set_weather("cloudy", true)
	m.mat_action(straw)
	await get_tree().create_timer(0.5).timeout
	check(m.mg_active and m.mg_type == "mash" and m.mg_cfg.get("mat", "") == "straw", "straw gather game started")
	await get_tree().create_timer(1.4).timeout
	m.mg_count = 2
	await get_tree().create_timer(0.3).timeout
	check((m.w["mat_pile"] as Node3D).get_child_count() == 2, "bundles pile up during game")
	m.end_game(true)
	await get_tree().create_timer(1.0).timeout
	check(m.mat_count("straw") == 3, "got 3 straw (%d)" % m.mat_count("straw"))
	check(not m.mat_ready("straw") and not (straw["node"].get_meta("full") as Node3D).visible, "spot empty after gathering")
	m.talking = false
	m.mat_action(straw)
	await get_tree().create_timer(0.3).timeout
	check(not m.mg_active, "empty spot does not start game")
	m.talking = false
	m.trips += 1
	check(m.mat_ready("straw"), "spot refills after a trip")
	# 진흙: 비 오는 날 두 배
	m.set_weather("rain", true)
	m.mat_action(clay)
	await get_tree().create_timer(0.5).timeout
	check(m.tool_node != null, "shovel in hand for clay")
	m.mg_count = 3
	m.end_game(true)
	await get_tree().create_timer(1.0).timeout
	check(m.mat_count("clay") == 6, "rain doubles clay (%d)" % m.mat_count("clay"))
	m.talking = false
	m.save_progress()
	cf = ConfigFile.new()
	cf.load(sp)
	check(int((cf.get_value("common", "mats", {}) as Dictionary).get("clay", 0)) == 6, "mats saved in common")
	m.queue_free()
	await get_tree().process_frame
	# 2) 이야기골: 목수 영감과 고친 초가
	cf = ConfigFile.new()
	cf.load(sp)
	cf.set_value("world", "chapter", "home")
	cf.set_value("world", "coins", 50)
	cf.set_value("common", "tales_done", ["ch1"])
	cf.set_value("common", "mats", {"straw": 12, "clay": 8})
	cf.set_value("common", "book", {"story": {"ch1": [true, true, true, true, false, false, false]}})
	cf.save(sp)
	m = await load_scene("res://home.tscn")
	if m.in_card:
		m.end_card()
	check(m.npcs.has("moksu"), "carpenter is in Story Hollow after Heungbu")
	check(m.house_stage == 1 and m.house_missing(2).is_empty(), "everything ready for stage 2")
	check(m.pile_root.get_child_count() >= 13, "yard shows straw bundles and mud heap")
	var room_n: int = m.room_things.size()
	m.start_house_work(2)
	await get_tree().create_timer(0.5).timeout
	check(m.mg_active and m.mg_type == "rhythm", "carpenter rhythm game")
	m.end_game(true)
	await get_tree().create_timer(1.0).timeout
	check(m.house_stage == 2, "house is now stage 2")
	check(m.mat_count("straw") == 0 and m.mat_count("clay") == 0 and m.coins >= 10 and m.coins <= 20, "materials and coins used (%d %d %d)" % [m.mat_count("straw"), m.mat_count("clay"), m.coins])
	check(m.room_things.size() == room_n and all_things_valid(m), "room rebuilt without broken spots")
	m.talking = false
	m.save_progress()
	m.queue_free()
	await get_tree().process_frame
	m = await load_scene("res://home.tscn")
	check(m.house_stage == 2 and all_things_valid(m), "stage 2 kept after reload")
	print("DONE fails=%d" % fails)
	get_tree().quit()
