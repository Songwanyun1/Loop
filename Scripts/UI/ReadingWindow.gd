extends CanvasLayer

## 独立模态层15：覆盖背包/常驻栏10，位于转场20之下。
## 阅读界面仅显示内容并提交关闭请求，遮罩同时拦截下层鼠标。
signal closed


func _ready() -> void:
	$Center/Panel/Margin/Content/Close.pressed.connect(func(): closed.emit())


func show_content(title: String, body: String) -> void:
	$Center/Panel/Margin/Content/Title.text = title
	$Center/Panel/Margin/Content/Body.text = body
	$Center/Panel/Margin/Content/Body.scroll_to_line(0)
	show()
	AudioManager.play_cue(&"ui_open")
	$Center/Panel/Margin/Content/Close.grab_focus()
