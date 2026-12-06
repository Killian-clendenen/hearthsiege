extends Node
var t0 := 0
var n := 0
func _process(_d):
	n += 1
	if n % 5 == 0:
		print("frame ", n, " ms/frame avg ", (Time.get_ticks_msec() - t0) / 5.0, " fps ", Engine.get_frames_per_second())
		t0 = Time.get_ticks_msec()
