extends Control

@onready var bar: ProgressBar = $Center/VBox/Bar
@onready var tip: Label = $Center/VBox/Tip

var _started := false
var _done: bool = false
const MENU := "res://scenes/main_menu.tscn"


func start_loading() -> void:
	_done = false
	_started = false
	bar.value = 0
	tip.text = "아레나 준비 중..."


func failed() -> void:
	_done = true
	tip.text = "메뉴를 불러오지 못했습니다."
	var retry := Button.new()
	retry.text = "다시 시도"
	UiTheme.style_button(retry)
	retry.pressed.connect(retry.queue_free)
	retry.pressed.connect(start_loading)
	$Center/VBox.add_child(retry)
	retry.grab_focus()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_font()
	bar.value = 0.0
	tip.text = "아레나 준비 중..."
	Sfx.ensure_web_unlocked()
	start_loading()


func _exit_tree() -> void:
	# 로딩 중 종료해도 백그라운드 작업이 엔진 정리 뒤에 텍스처를 읽지 않게 한다.
	if _started and not _done:
		ResourceLoader.load_threaded_get(MENU)


func _apply_font() -> void:
	UiTheme.apply_font($Center/VBox/Title, 42)
	UiTheme.apply_font(tip, 16)


func _process(_delta: float) -> void:
	if _done:
		return
	if not _started:
		_started = true
		if ResourceLoader.load_threaded_request(MENU,"PackedScene") != OK:
			failed()
		return
	var progress := []
	var status := ResourceLoader.load_threaded_get_status(MENU,progress)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not progress.is_empty():
			bar.value = progress[0]*100
		return
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		failed()
		return
	var scene := ResourceLoader.load_threaded_get(MENU) as PackedScene
	_done = true
	bar.value = 100
	if scene == null or get_tree().change_scene_to_packed(scene) != OK:
		failed()
