class_name LoadingScreen
extends CanvasLayer
## A progress bar shown while the world is being made.

## The progress bar.
var _bar := ProgressBar.new()
## Says what is being done.
var _stage := Label.new()

## Builds the screen.
func _ready() -> void:
	layer = 5
	var back := ColorRect.new()
	back.color = UiTheme.BACKDROP
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.theme = UiTheme.theme()
	add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	centre.add_child(column)
	_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.heading(_stage, 20)
	column.add_child(_stage)
	_bar.custom_minimum_size = Vector2(520, 26)
	column.add_child(_bar)

## Sets the stage name and how far through it is.
func show_progress(stage: String, share: float) -> void:
	_stage.text = stage
	_bar.value = share * 100.0
