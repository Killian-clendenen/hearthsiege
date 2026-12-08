extends Node
func run(main, _args) -> void:
	Game.reset_run()
	Game.world_seed = 777
	await main.build_world({}, true)
	var w: World = main.world
	var p := w.player.global_position
	for t in ["wolf", "goblin", "chieftain", "bear", "troll", "werewolf", "skeleton", "skeleton_warrior", "skeleton_archer", "skeleton_mage", "boss", "orc_raider", "lizardman", "lizard_shaman", "bandit", "bandit_archer", "bandit_lord", "cultist", "cult_leader", "ogre", "giant", "dragon", "deer", "stag", "bird"]:
		var e := w.make_enemy(t, p + Vector3(40, 0, 40), "x", false)
		var miss := []
		var got := {}
		for k in ["idle", "combat_idle", "walk", "run", "attack1", "attack2", "attack3", "attack2h", "spin", "stab", "shoot", "cast", "summon", "taunt", "hit", "death"]:
			got[k] = e.anims.get(k, "")
			if String(got[k]) == "":
				miss.append(k)
		print("ANIM %s single=%s missing=%s atk=%s/%s cast=%s hit=%s idle=%s all=%s" % [t, e.single_anim, miss, got["attack1"], got["attack3"], got["cast"], got["hit"], got["idle"], (e.anim.get_animation_list() if e.anim else [])])
		e.queue_free()
	main.safe_quit(0)
