extends SceneTree

var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ") + message)

func frames(count: int) -> void:
	for i in range(count): await process_frame

func capture(label: String) -> void:
	if "--capture-animations" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/player-animation-" + label + ".png")

func run() -> void:
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://Scenes/Main.tscn").instantiate()
	main.persistence_enabled = false
	main.monster_enabled = false
	root.add_child(main)
	if "--capture-animations" in OS.get_cmdline_user_args():
		main.get_node("FlashlightController").unlit_darkness = 0.0
	await frames(10)
	var player: CharacterBody2D = main.get_node("Player")
	var art: AnimatedSprite2D = player.get_node("Visual/Artwork")
	var clips: SpriteFrames = player.animation_frames
	check(clips.get_frame_count(&"walk") == 24 and clips.get_frame_count(&"run") == 14, "38 frames bound to actual player")
	var normalized := true
	for clip in [&"walk", &"run"]:
		for index in range(clips.get_frame_count(clip)):
			var image := clips.get_frame_texture(clip, index).get_image()
			normalized = normalized and image.get_size() == Vector2i(512, 640) and image.get_pixel(0, 0).a == 0.0
	check(normalized, "Both sequences share a transparent canvas")
	check(art.visible and not player.get_node("Visual/Body").visible, "Animated artwork replaces placeholder body")
	check(art.animation == &"idle" and clips.get_frame_count(&"idle") == 1, "Standing uses a stable fallback frame")
	check(is_equal_approx(player.position.y, main.get_node("WorldController").current_room.floor_y), "Character feet remain on the room floor")
	await capture("idle")
	Input.action_press("move_right")
	await frames(10)
	check(art.animation == &"walk" and art.is_playing(), "Actual movement starts walking animation")
	check(player.visual.scale.x > 0.0, "Rightward movement faces right")
	var before := art.frame
	await frames(6)
	check(art.frame != before, "Walking frames advance during movement")
	await capture("walk")
	Input.action_press("run")
	await frames(10)
	check(art.animation == &"run" and is_equal_approx(art.speed_scale, 1.0), "Shift selects running at normal playback speed")
	await capture("run")
	player.apply_injury()
	await frames(3)
	check(art.animation == &"run" and is_equal_approx(art.speed_scale, 0.8), "Injured running playback follows reduced movement speed")
	Input.action_release("run")
	Input.action_release("move_right")
	Input.action_press("move_left")
	await frames(8)
	check(art.animation == &"walk" and player.visual.scale.x < 0.0, "Leftward walking mirrors the same frames")
	await capture("left")
	Input.action_press("crouch")
	await frames(4)
	check(art.animation == &"walk" and art.speed_scale < 1.0 and player.visual.scale.y < 1.0, "Crouching retains the existing pose and uses slower walking fallback")
	Input.action_release("crouch")
	player.set_control_enabled(false)
	await frames(4)
	check(art.animation == &"idle" and is_zero_approx(player.velocity.x), "Input lock returns animation to standing")
	Input.action_release("move_left")
	print("PLAYER_ANIMATION_SMOKE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	main.queue_free()
	await frames(4)
	quit(0 if failures == 0 else 1)
