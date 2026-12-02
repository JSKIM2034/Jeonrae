extends Node
# 박 첨지 물꼬 2단계 (2026-12-01 사용자 요청): 도랑 파기에 이기면 용두레 놀이로 이어지고,
# 초록 칸에서 떼면 물이 한 통씩, 너무 오래 담그면 기회가 줄고, 다 퍼 올리면 논에 물이 차요. 1단계는 저장돼요
var m
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("OK   " if ok else "FAIL ") + what)
func settle() -> void:
	for i in 300:
		await get_tree().process_frame
		if m.in_card:
			if m.card_tween != null:
				m.card_tween.kill()
			m.end_card()
		elif m.talking and not m.asking:
			m.last_advance_ms = 0
			m.next_line()
		elif not m.mg_active or m.mg_hold <= 0.0:
			if i > 5:
				return
func _ready() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	# 주인공을 이미 고른 저장으로 시작 (처음 켤 때 고르기 창이 뜨지 않게)
	var _hero_cf := ConfigFile.new()
	_hero_cf.set_value("ui", "hero", OS.get_environment("TEST_HERO") if OS.get_environment("TEST_HERO") != "" else "hero")
	_hero_cf.save("user://save.cfg")
	m = load("res://main.tscn").instantiate()
	m.set("cam_hint_seen", true)
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.5).timeout
	await settle()
	check(m.paddy_water != null and not m.paddy_water.visible and m.paddy_cracks.visible, "paddy dry before")
	check(m.ditch_plug.visible and not m.ditch_open.visible, "plug in water gate")
	check(m.yongdure != null, "yongdure stands by the pond")
	var v: Dictionary = m.villagers["park"]
	m.start_game(v["game"], v["cfg"], m.villager_game_done.bind("park"))
	await get_tree().create_timer(1.0).timeout
	m.end_game(true)
	await get_tree().create_timer(0.3).timeout
	check(m.mg_active and m.mg_type == "lift", "stage 2 lift starts (%s)" % m.mg_type)
	check(m.park_dug and m.mischief.get("park", 0) != 2, "dug but not done yet")
	await get_tree().create_timer(4.5).timeout
	# 너무 오래 담그면 기회가 줄어요
	var lives: int = m.mg_lives
	m.custom_press(Vector2(10, 10))
	m.cg["fill"] = 1.2
	await get_tree().create_timer(0.2).timeout
	check(m.mg_lives == lives - 1, "overfill loses a try")
	await get_tree().create_timer(1.2).timeout
	# 찔끔 퍼 올리면 세지 않아요
	m.custom_press(Vector2(10, 10))
	m.cg["fill"] = 0.05
	m.custom_release(Vector2(10, 10))
	check(m.mg_count == 0, "too early does not count")
	await get_tree().create_timer(1.2).timeout
	for k in 6:
		m.custom_press(Vector2(10, 10))
		m.cg["fill"] = (float(m.cg["z0"]) + float(m.cg["z1"])) / 2.0
		m.custom_release(Vector2(10, 10))
		await get_tree().create_timer(1.1).timeout
	await settle()
	check(m.mischief.get("park", 0) == 2, "park done after lifting")
	await get_tree().create_timer(3.0).timeout
	check(m.paddy_water.visible and not m.paddy_cracks.visible, "paddy wet after")
	check(m.ditch_open_water.visible and not m.ditch_plug.visible, "ditch flows after")
	# 저장: 1단계만 끝낸 상태가 이어져요
	var st: Dictionary = m.chapter_state()
	check(st.has("park_dug") and st["park_dug"] == true, "park_dug saved")
	print("DONE fails=%d" % fails)
	get_tree().quit()
