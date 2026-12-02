extends Node
# 주인공 고르기 (2026-12-02): 처음 켤 때만 남자/여자 주인공을 고르고, 그 뒤엔 설정에서 바꿔요.
# 예전 저장은 남자 주인공으로 이어지고, 고른 주인공은 다른 마을에서도 그대로
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("OK   " if ok else "FAIL ") + what)
func load_scene(path: String) -> Node:
	var m = load(path).instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.0).timeout
	return m
func body_file(m) -> String:
	for n in m.player_body.find_children("*", "Skeleton3D", true, false):
		return str(n.get_path())
	return ""
func _ready() -> void:
	var sp := ProjectSettings.globalize_path("user://save.cfg")
	DirAccess.remove_absolute(sp)
	# 1) 처음 켤 때: 고르기 창이 뜨고 이야기 카드는 아직
	var m = await load_scene("res://home.tscn")
	check(m.hero_choice_open and m.hero_choice_overlay.visible, "first launch shows hero choice")
	check(m.is_busy(), "busy while choosing")
	check(not m.in_card, "intro card waits for choice")
	var boy_body = m.player_body
	m.set_hero("hero_girl")
	await get_tree().process_frame
	check(m.player_body != boy_body and is_instance_valid(m.player_body) and m.player_body.has_meta("skel"), "girl body swapped in with skeleton")
	check(m.player_body.has_meta("anim") and (m.player_body.get_meta("anim") as AnimationPlayer).has_animation("Walking"), "girl has walking animation")
	check(m.player.get_children().filter(func(c): return c is CollisionShape3D).size() == 1, "one collision shape kept")
	m.close_hero_choice()
	await get_tree().create_timer(0.5).timeout
	check(not m.hero_choice_open and m.in_card, "intro card after choice")
	var cf := ConfigFile.new()
	cf.load(sp)
	check(cf.get_value("ui", "hero", "") == "hero_girl", "choice saved")
	m.queue_free()
	await get_tree().process_frame
	# 2) 다시 켜면 묻지 않고 여자 주인공, 다른 마을에서도
	m = await load_scene("res://main.tscn")
	check(not m.hero_choice_open, "no choice on next launch")
	check(m.hero_kind == "hero_girl", "girl in other village")
	# 3) 설정에서 바꾸기
	m.hero_buttons["hero"].pressed.emit()
	await get_tree().process_frame
	cf = ConfigFile.new()
	cf.load(sp)
	check(m.hero_kind == "hero" and cf.get_value("ui", "hero", "") == "hero", "settings switch to boy saved")
	m.queue_free()
	await get_tree().process_frame
	# 4) 예전 저장(주인공 칸 없음) → 묻지 않고 남자 주인공
	DirAccess.remove_absolute(sp)
	cf = ConfigFile.new()
	cf.set_value("world", "version", 2)
	cf.set_value("world", "coins", 12)
	cf.set_value("world", "chapter", "home")
	cf.set_value("home", "met_granny", true)
	cf.save(sp)
	m = await load_scene("res://home.tscn")
	check(not m.hero_choice_open and m.hero_kind == "hero", "old save keeps boy without asking")
	cf = ConfigFile.new()
	cf.load(sp)
	check(cf.get_value("ui", "hero", "") == "hero", "old save marked boy")
	print("DONE fails=%d" % fails)
	get_tree().quit()
