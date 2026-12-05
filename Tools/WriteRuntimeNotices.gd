extends SceneTree

func _initialize() -> void:
	var file := FileAccess.open("res://Builds/Windows-Preview/Godot-LICENSE.txt", FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(Engine.get_license_text())
	file.store_string("\n\nThird party components\n" + JSON.stringify(Engine.get_copyright_info(), "\t"))
	var licenses := Engine.get_license_info()
	for name in licenses:
		file.store_string("\n\n" + str(name) + "\n" + str(licenses[name]))
	file.close()
	quit()
