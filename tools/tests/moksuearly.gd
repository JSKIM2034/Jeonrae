extends Node
# 목수 영감은 할머니께 인사하면 바로 내 집 앞에 와요 (2026-12-03 사용자 결정). 흥부와 놀부를 끝내기 전엔 떠돌이 목수로 소개
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("OK   " if ok else "FAIL ") + what)
func load_home(met: bool) -> Node:
	var sp := ProjectSettings.globalize_path("user://save.cfg")
	DirAccess.remove_absolute(sp)
	var cf := ConfigFile.new()
	cf.set_value("ui", "hero", OS.get_environment("TEST_HERO") if OS.get_environment("TEST_HERO") != "" else "hero")
	cf.set_value("world", "chapter", "home")
	cf.set_value("world", "version", 2)
	cf.set_value("home", "data", {"met": met, "stage": 1})
	cf.save(sp)
	var m = load("res://home.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.5).timeout
	if m.in_card:
		m.end_card()
	return m
func _ready() -> void:
	var m = await load_home(false)
	check(not m.npcs.has("moksu"), "no carpenter before greeting granny")
	m.talk_granny()
	await get_tree().create_timer(0.3).timeout
	for i in 12:
		if m.talking:
			m.advance_dialog() if m.has_method("advance_dialog") else null
		await get_tree().create_timer(0.1).timeout
	m.met_granny = true
	m.update_moksu()
	check(m.npcs.has("moksu"), "carpenter appears after greeting granny")
	m.queue_free()
	await get_tree().process_frame
	m = await load_home(true)
	check(m.npcs.has("moksu") and not m.tales.has("ch1"), "carpenter is home before Heungbu is finished")
	m.talking = false
	m.talk_moksu()
	await get_tree().create_timer(0.3).timeout
	check(m.talking and not m.mg_active, "carpenter tells what is needed")
	print("DONE fails=%d" % fails)
	get_tree().quit()
