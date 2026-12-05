extends SceneTree

## 系统9真实界面、独立设置文件、资源替换和编辑器房间校验。
var checks: int = 0
var failures: int = 0
var main: Node
var capture_enabled: bool
const SETTINGS = "user://system9-test-settings.cfg"

func _initialize() -> void:
	create_timer(80, true, false, true).timeout.connect(func(): push_error("系统9检查超时"); quit(2))
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ") + message)

func frames(count: int = 4) -> void:
	for i in range(count): await process_frame

func tap(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	await frames(2)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await frames(2)

func capture(name: String) -> void:
	if not capture_enabled: return
	await frames(8)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/system9-" + name + ".png")

func run() -> void:
	root.size = Vector2i(1280, 720)
	var audio := root.get_node("AudioManager")
	audio.settings_path = SETTINGS
	if "--verify-settings" in OS.get_cmdline_user_args():
		audio.load_settings()
		check(is_equal_approx(audio.volumes[&"master"], 0.37) and is_equal_approx(audio.volumes[&"ambience"], 0.42) and is_zero_approx(audio.volumes[&"sfx"]), "独立进程恢复三项音量")
		check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "重启保留音效静音")
		finish()
		return
	capture_enabled = "--capture-ui" in OS.get_cmdline_user_args()
	main = load("res://Scenes/Main.tscn").instantiate()
	main.persistence_enabled = false
	main.monster_enabled = false
	root.add_child(main)
	await frames()
	var loop: Node = main.get_node("LoopController")
	loop.saves.path = "user://system9-test-save.json"
	var bag: Node = main.get_node("InventoryWindow")
	var world: Node = main.get_node("WorldController")
	var player: Node = main.get_node("Player")
	var crafting: Node = main.get_node("CraftingController")
	var puzzle: Node = main.get_node("MainlineController").window
	check(not main.get_node("DebugControls").enabled, "正常游戏默认关闭调试输入")
	var phase: float = loop.state.subjective_seconds if "subjective_seconds" in loop.state else loop.state.total_seconds
	await tap(KEY_K)
	await tap(KEY_F7)
	check(loop.state.loop_number == 1 and player.injury_level == 0, "K/F7不会修改正常游戏状态")
	check(bag.has_node("%Overlay") and crafting.window.has_node("%Equation") and puzzle.has_node("%Body"), "主要窗口使用实际可编辑场景节点")
	await capture("game")
	await tap(KEY_ESCAPE)
	check(loop.window.mode == "menu" and paused and not player.control_enabled, "Esc打开菜单并暂停与锁定角色")
	await capture("menu")
	var focus: Control = root.gui_get_focus_owner()
	await tap(KEY_DOWN)
	check(root.gui_get_focus_owner() != focus, "菜单方向键能切换键盘焦点")
	loop.window.view.get_node("%Settings").pressed.emit()
	await frames()
	check(loop.window.subpage == "settings", "声音设置可从实际菜单进入")
	loop.window.view.get_node("%Master").value = 37
	loop.window.view.get_node("%Ambience").value = 42
	loop.window.view.get_node("%Sfx").value = 0
	check(is_equal_approx(audio.volumes[&"master"], 0.37) and is_equal_approx(audio.volumes[&"ambience"], 0.42), "实际滑块正确控制各自音量分类")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")) and AudioServer.get_bus_send(AudioServer.get_bus_index("UI")) == &"SFX", "零音量静音音效和界面分组")
	var noises := [0]
	main.get_node("ItemWorldController").noise_emitted.connect(func(_r, _p, _s, _k): noises[0] += 1)
	main.get_node("ItemWorldController").noise_emitted.emit(&"room_403", Vector2(10, 520), 2.0, &"drop")
	check(noises[0] == 1, "声音静音不阻止玩法声源事件")
	await capture("settings")
	await tap(KEY_ESCAPE)
	check(loop.window.mode == "menu" and loop.window.subpage.is_empty() and paused, "设置Esc只返回暂停菜单，世界仍暂停")
	var config := ConfigFile.new()
	check(config.load(SETTINGS) == OK and is_equal_approx(config.get_value("audio", "master"), 0.37), "音量写入独立设置文件")
	loop.window.view.get_node("%Controls").pressed.emit()
	await frames()
	await capture("controls")
	await tap(KEY_ESCAPE)
	loop.window.view.get_node("%NewGame").pressed.emit()
	check(loop.window.subpage == "confirm_new", "新游戏保留明确确认页")
	await tap(KEY_ESCAPE)
	check(loop.state.loop_number == 1 and loop.window.subpage.is_empty(), "Esc取消新局，不清除当前进度")
	await tap(KEY_ESCAPE)
	check(not paused and player.control_enabled, "关闭菜单恢复控制")
	audio.set_volume(&"sfx", 0.8)
	await tap(KEY_TAB)
	check(bag.opened and paused, "背包保持既有暂停行为")
	await capture("inventory")
	bag.show_page(2)
	await capture("notes")
	await tap(KEY_ESCAPE)
	await tap(KEY_C)
	check(crafting.window.opened and paused, "可编辑合成场景仍能正常打开")
	await capture("crafting")
	await tap(KEY_ESCAPE)
	# 手动调整场景节点后configure不得重建或重置布局。
	var custom: Node = load("res://Scenes/UI/InventoryWindow.tscn").instantiate()
	custom.get_node("%Overlay").offset_left = -450
	root.add_child(custom)
	custom.configure(main.get_node("ItemWorldController"), main.get_node("InteractionController"))
	check(custom.get_node("%Overlay").offset_left == -450 and custom.get_node("%QuickSlots0") == custom.quick_slots[0], "场景自定义坐标与槽位节点在configure后保留")
	custom.queue_free()
	await frames()
	for id in [&"ui_click", &"pickup", &"alarm_ring", &"radio", &"ambience", &"death"]:
		check(audio.cue(id) != null and audio.cue(id).stream != null, "可替换声音资源可加载：" + str(id))
	var original: AudioStream = audio.cue(&"pickup").stream
	audio.cue(&"pickup").stream = audio.cue(&"ui_click").stream
	var voice: AudioStreamPlayer = audio.play_cue(&"pickup")
	check(voice != null and voice.stream == audio.cue(&"ui_click").stream, "替换Resource中的声音后播放使用新素材")
	audio.cue(&"pickup").stream = original
	for i in range(55): audio.play_cue(&"footstep")
	check(audio._voices.size() <= audio.library.max_voices, "重复音效的播放器数量受资源配置限制")
	var catalog: HotelRoomCatalog = world.room_catalog
	for id in catalog.rooms:
		var room: Node = catalog.rooms[id].instantiate()
		var errors := preload("res://addons/hotel_layout/LayoutValidator.gd").validate_room(room, catalog)
		check(errors.is_empty(), "房间目录与门/出生点校验：" + str(id) + " " + ";".join(errors))
		room.free()
	# 最终快照仍由原有存档校验器验证。
	check(loop.saves.validate(loop.snapshot()), "UI和音频接入后完整快照仍合法")
	check(loop.save_now() and loop.load_game(), "正式业务的保存/读取接口保持可用")
	await frames()
	check(loop.request_death(&"debug"), "建立尸体窗口与随身记录的真实夹具")
	for i in range(150):
		await frames(1)
		if not loop.busy: break
	player.place_in_room(world.current_room.to_global(loop.state.corpse.position), world.current_room.get_camera_bounds())
	await frames()
	check(loop.window.open_corpse(), "实际尸体窗口可打开")
	await frames()
	await capture("corpse")
	var corpse_view: Control = loop.window.corpse_view
	var record: Button = corpse_view.record_items.get_child(0)
	var id: StringName = record.record_id
	await drag(record, corpse_view.record_target)
	check(loop.items.has_record(loop.items.definition_for(id).type_id), "真实GUI拖拽可将尸体记录放入左侧记录区")
	loop.window.close_window()
	loop.state.world_flags.escaped = true
	puzzle.show_ending()
	check(puzzle.mode == "ending" and paused, "基础结局接入可替换场景且暂停世界")
	check(not audio._loops.has(&"background"), "结局暂停前清理环境声，避免依赖已暂停的游戏帧")
	await capture("ending")
	# 保留给独立进程读取的确定音量；不访问正式设置文件。
	audio.set_volume(&"master", 0.37)
	audio.set_volume(&"ambience", 0.42)
	audio.set_volume(&"sfx", 0)
	check(audio.save_settings(), "写入重启验证夹具")
	finish()

func drag(source: Control, target: Control) -> void:
	var start := source.get_global_rect().get_center()
	var end := target.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = start
	motion.global_position = start
	Input.parse_input_event(motion)
	var button := InputEventMouseButton.new()
	button.position = start
	button.global_position = start
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	Input.parse_input_event(button)
	await frames()
	motion = InputEventMouseMotion.new()
	motion.position = start + Vector2(15, 15)
	motion.relative = Vector2(15, 15)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(motion)
	await frames()
	motion = InputEventMouseMotion.new()
	motion.position = end
	motion.global_position = end
	motion.relative = end - start
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(motion)
	await frames()
	button = InputEventMouseButton.new()
	button.position = end
	button.global_position = end
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = false
	Input.parse_input_event(button)
	await frames()

func finish() -> void:
	print("PRESENTATION_SMOKE: %s (%d checks)" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)
