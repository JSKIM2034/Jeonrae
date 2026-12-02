extends Node
func _ready() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	# 주인공을 이미 고른 저장으로 시작 (처음 켤 때 고르기 창이 뜨지 않게)
	var _hero_cf := ConfigFile.new()
	_hero_cf.set_value("ui", "hero", OS.get_environment("TEST_HERO") if OS.get_environment("TEST_HERO") != "" else "hero")
	_hero_cf.save("user://save.cfg")
	var m = load("res://chapter3.tscn").instantiate()
	add_child(m)
	await get_tree().create_timer(3.0).timeout
	print("CH3 OK ", m.player != null)
	get_tree().quit()
