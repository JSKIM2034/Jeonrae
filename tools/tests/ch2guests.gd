extends Node
# 떡 돌리기 손님이 마을 여기저기 흩어져 있어요 (2026-12-06 사용자 요청: 술래잡기처럼 찾기)
# 손님끼리 멀리 떨어져 있음, 땅 위에 서 있음, 잔칫집 영감이 못 드린 손님 자리를 귀띔, 셋 다 드리면 3/3
var m
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("OK   " if ok else "FAIL ") + what)
func settle() -> void:
	var idle := 0
	var guard := 0
	while idle < 10 and guard < 3000:
		guard += 1
		await get_tree().process_frame
		if m.in_card:
			idle = 0
			if m.card_tween != null:
				m.card_tween.kill()
			m.end_card()
		elif m.talking:
			idle = 0
			if m.asking:
				m.on_option(0)
			else:
				m.last_advance_ms = 0
				m.next_line()
		else:
			idle += 1
func _ready() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	var cf := ConfigFile.new()
	cf.set_value("ui", "hero", OS.get_environment("TEST_HERO") if OS.get_environment("TEST_HERO") != "" else "hero")
	cf.save("user://save.cfg")
	m = load("res://chapter2.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.5).timeout
	await settle()
	var ids := ["guest1", "guest2", "guest3"]
	var min_d := 999.0
	for i in 3:
		for j in range(i + 1, 3):
			min_d = minf(min_d, Vector2(m.GUEST_POS[ids[i]].x, m.GUEST_POS[ids[i]].z).distance_to(Vector2(m.GUEST_POS[ids[j]].x, m.GUEST_POS[ids[j]].z)))
	check(min_d > 12.0, "guests are spread apart (closest %.1f m)" % min_d)
	for g in ids:
		var n: Node3D = m.npcs[g]
		check(absf(n.global_position.y - m.height_at(n.global_position.x, n.global_position.z)) < 0.05, g + " stands on the ground")
		check(n.global_position.distance_to(m.on_ground(0, 46)) > 14.0, g + " is not right at the start spot")
	m.talk_to("mom"); await settle()
	m.talk_to("host"); await settle()
	m.feast["pound"] = true
	m.feast["tteok"] = true
	# 영감에게 다시 물으면 못 드린 손님 귀띔
	m.talk_to("host"); await settle()
	check(m.GUEST_HINT.has("guest1") and m.GUEST_HINT["guest1"] != "", "host has a hint for each guest")
	for g in ids:
		m.talk_to(g); await settle()
	check(m.delivered.size() == 3, "all three guests got rice cakes (%d/3)" % m.delivered.size())
	print("DONE fails=%d" % fails)
	get_tree().quit()
