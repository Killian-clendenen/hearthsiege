extends Node
func run(_m, _args) -> void:
	var t = load("res://tests/test_main.gd").new()
	add_child(t)
	await t._updater_tests()
	print("UPDATER DONE")
	get_tree().quit()
