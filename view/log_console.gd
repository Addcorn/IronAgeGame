class_name LogConsole
extends Window
## A second window showing the log as it is written. F3 shows or hides it.

## Most lines the window keeps.
const KEEP_LINES := 3000
## Colour of each kind of line.
const COLOURS := {
	"ERROR": "ff6b6b", "WARNING": "ffc857", "STUTTER": "ffc857", "LOAD": "8ab4f8",
	"FPS": "9be39b", "TIME": "9be39b", "MEMORY": "9be39b", "TEST": "c9a0ff",
	"MAP": "7fd6d0", "ACTION": "e8e2d0", "GAME": "ffffff", "NEWS": "e0c080",
	"WORLD": "9be39b", "SYSTEM": "9a9a9a", "STATUS": "b8d080",
}
## Filter buttons and the kinds of line each covers.
const FILTERS := {
	"Problems": ["ERROR", "WARNING", "STUTTER"],
	"Loading": ["LOAD", "MAP", "SYSTEM"],
	"Speed": ["FPS", "TIME", "MEMORY", "WORLD"],
	"Play": ["GAME", "ACTION", "NEWS", "STATUS", "TEST"],
}

## The one log window.
static var _window: LogConsole

## The text shown.
var _text := RichTextLabel.new()
## Lines received so far.
var _lines: Array[String] = []
var _shown := {}   ## filter name -> ticked

## Makes the console once. It stays through reloads of the game scene.
static func ensure(from: Node) -> void:
	if _window != null or DisplayServer.get_name() == "headless":
		return
	_window = LogConsole.new()
	from.get_tree().root.add_child.call_deferred(_window)

## Shows or hides the window.
static func toggle() -> void:
	if _window == null:
		return
	_window.visible = not _window.visible
	Settings.set_value("console", _window.visible)
	_window._free_running()

## Makes it a separate window, hidden.
func _init() -> void:
	# Both must be set before the window is shown.
	visible = false
	force_native = true  # a real window of its own, not one inside the game

## Without this the console waits for the screen as well as the game does, which
## caps the frame rate even while a test has turned V-Sync off.
func _free_running() -> void:
	if visible:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED, get_window_id())

## Builds the window's contents.
func _ready() -> void:
	title = "Iron Age - log"
	transient = false
	unfocusable = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_place()
	close_requested.connect(LogConsole.toggle)
	window_input.connect(_on_input)

	var back := ColorRect.new()
	back.color = Color("14161c")
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)

	var bar := HBoxContainer.new()
	column.add_child(bar)
	for entry_name: String in FILTERS:
		var box := CheckBox.new()
		box.text = entry_name
		box.button_pressed = true
		_shown[entry_name] = true
		box.toggled.connect(func(on: bool) -> void:
			_shown[entry_name] = on
			_redraw())
		bar.add_child(box)
	var folder := Button.new()
	folder.text = "Open log folder"
	folder.pressed.connect(func() -> void:
		OS.shell_open(ProjectSettings.globalize_path(GameLog.folder())))
	bar.add_child(folder)

	_text.bbcode_enabled = true
	_text.scroll_following = true
	_text.selection_enabled = true
	_text.context_menu_enabled = true
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Courier New", "monospace"])
	_text.add_theme_font_override("normal_font", mono)
	_text.add_theme_font_size_override("normal_font_size", 13)
	column.add_child(_text)
	visible = Settings.get_value("console", true)
	_free_running()

## Beside the game if the screen has room, otherwise over its right-hand side.
func _place() -> void:
	var screen := DisplayServer.screen_get_usable_rect()
	var game := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	var spare := screen.end.x - game.end.x
	var shift := 0
	if spare < 620 and screen.size.x - game.size.x >= 620:
		shift = 620 - spare  # slide the game left to make room
		DisplayServer.window_set_position(game.position - Vector2i(shift, 0))
		spare = 620
	var width := clampi(spare - 10, 620, 900)
	size = Vector2i(width, mini(game.size.y, screen.size.y - 60))
	position = Vector2i(mini(game.end.x - shift + 5, screen.end.x - width), maxi(game.position.y, screen.position.y + 32))

## F3 in this window hides it.
func _on_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		LogConsole.toggle()

## Adds lines logged since the last frame.
func _process(_delta: float) -> void:
	var new := GameLog.take_unread()
	if new.is_empty():
		return
	for line in new:
		_lines.append(line)
		if _wanted(line):
			_append(line)
	if _lines.size() > KEEP_LINES * 5 / 4:
		_lines = _lines.slice(_lines.size() - KEEP_LINES)
		_redraw()

## The kind of a log line.
func _kind(line: String) -> String:
	return line.get_slice("] ", 1).get_slice(" ", 0)

## Whether the filters let a line through.
func _wanted(line: String) -> bool:
	var kind := _kind(line)
	for entry_name: String in FILTERS:
		if kind in FILTERS[entry_name]:
			return _shown[entry_name]
	return true

## Writes one line in its colour.
func _append(line: String) -> void:
	_text.push_color(Color(COLOURS.get(_kind(line), "dddddd")))
	_text.add_text(line + "\n")
	_text.pop()

## Rewrites the text after the filters change.
func _redraw() -> void:
	_text.clear()
	for line in _lines:
		if _wanted(line):
			_append(line)
