extends Node
func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout
func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "VisualInstance3D", true, false):
		var vi := c as VisualInstance3D
		if vi is Light3D or not vi.is_visible_in_tree():
			continue
		var b := vi.global_transform * vi.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out
func run(main, args: Dictionary) -> void:
	main.args["seed"] = "424242"
	await main.show_title()
	await main.start_new(Game.world_seed)
	var w = main.world
	w.god_mode = true
	var p: Vector3 = w.player.global_position
	print("SZ hero ", _aabb(w.player.model).size)
	for t in ["giant_bat", "bog_wasp", "giant_snake", "green_slime", "green_hag", "hag_mother", "viper_queen", "wolf", "giant_spider", "troll"]:
		var e: Actor = w.make_enemy(t, p + Vector3(20, 0, 0), "sz")
		e.ai_enabled = false
		await secs(0.6)
		var sk := e.model.find_children("*", "Skeleton3D", true, false)
		print("SZ ", t, " ", _aabb(e.model).size, " skel ", sk.size(), " anim ", e.cur_anim, " model_scale ", e.model.scale)
		if sk.size() > 0:
			var s3: Skeleton3D = sk[0]
			var lo := Vector3(1e9, 1e9, 1e9)
			var hi := -lo
			for bi in s3.get_bone_count():
				var gp: Vector3 = s3.global_transform * s3.get_bone_global_pose(bi).origin
				lo = lo.min(gp)
				hi = hi.max(gp)
			var sc := s3.get_bone_global_pose(0).basis.get_scale()
			print("SZB ", t, " bones ", s3.get_bone_count(), " extent ", hi - lo, " root_scale ", sc)
			if e.anim:
				for an in e.anim.get_animation_list():
					var A: Animation = e.anim.get_animation(an)
					var nsc := 0
					for ti in A.get_track_count():
						if A.track_get_type(ti) == Animation.TYPE_SCALE_3D:
							nsc += 1
					print("SZA ", t, " ", an, " scale_tracks ", nsc)
		e.queue_free()
	get_tree().quit()
