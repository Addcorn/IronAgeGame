class_name GameLog
extends RefCounted
## Writes what the game is doing to a text file, so problems and slow spots can
## be looked into afterwards. Run from the Godot editor, the files go in the
## project's logs folder; an exported game puts them in its user data folder.
## Safe to call from any thread.

const KEEP := 10              ## this many of each kind of file are kept
const SAME_ERROR_LIMIT := 5   ## then an error that keeps repeating is dropped
## Most lines kept for the on-screen log before old ones are dropped.
const UNREAD_LIMIT := 2000

## Path of this session's log file.
static var path := ""
## The open log file.
static var _file: FileAccess
## Guards the log, which several threads write to.
static var _mutex := Mutex.new()
## Set once logging has begun.
static var _started := false
static var _seen := {}        ## error -> times logged
## Catches the engine's own errors and warnings.
static var _catcher: Logger
static var _unread := PackedStringArray()  ## lines the console has yet to show

## The lines written since this was last called.
static func take_unread() -> PackedStringArray:
	_mutex.lock()
	var lines := _unread
	_unread = PackedStringArray()
	_mutex.unlock()
	return lines

## Where log files are written.
static func folder() -> String:
	return "res://logs" if OS.has_feature("editor") else "user://logs/game"

## A file name with the date and time in it, after clearing out old ones.
static func new_file(prefix: String) -> String:
	var dir := folder()
	DirAccess.make_dir_recursive_absolute(dir)
	if not FileAccess.file_exists(dir.path_join(".gdignore")):  # Godot: don't import these
		FileAccess.open(dir.path_join(".gdignore"), FileAccess.WRITE)
	var old := Array(DirAccess.get_files_at(dir)).filter(
		func(name: String) -> bool: return name.begins_with(prefix))
	old.sort()
	while old.size() >= KEEP:
		DirAccess.remove_absolute(dir.path_join(old.pop_front()))
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	return dir.path_join("%s%s.log" % [prefix, stamp])

## Opens this run's log. Calling it again does nothing.
static func start() -> void:
	if _started:
		return
	_started = true
	path = new_file("session_")
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		return
	_catcher = Catcher.new()
	OS.add_logger(_catcher)
	for line in system_lines():
		write("SYSTEM", line)

## Details of the computer, for the top of the log.
static func system_lines() -> PackedStringArray:
	var screen := DisplayServer.screen_get_size()
	var window := DisplayServer.window_get_size()
	var hz := DisplayServer.screen_get_refresh_rate()
	return PackedStringArray([
		"Godot %s, %s build, %s %s" % [Engine.get_version_info().string,
			"debug" if OS.is_debug_build() else "release", OS.get_name(), OS.get_version()],
		"Processor: %s (%d threads)" % [OS.get_processor_name(), OS.get_processor_count()],
		"Graphics: %s (%s), %s renderer" % [RenderingServer.get_video_adapter_name(),
			RenderingServer.get_video_adapter_vendor(), RenderingServer.get_current_rendering_method()],
		"Memory: %.1f GB" % (OS.get_memory_info().physical / 1073741824.0),
		"Screen %d x %d at %s, window %d x %d, V-Sync mode %d" % [screen.x, screen.y,
			"%d Hz" % roundi(hz) if hz > 0.0 else "an unknown refresh rate", window.x, window.y,
			DisplayServer.window_get_vsync_mode()],
	])

## Adds a line to the log.
static func write(kind: String, text: String) -> void:
	var line := "[%9.3f] %-7s %s" % [Time.get_ticks_msec() / 1000.0, kind, text]
	_mutex.lock()
	_unread.append(line)
	if _unread.size() > UNREAD_LIMIT:
		_unread = _unread.slice(_unread.size() - UNREAD_LIMIT)
	if _file != null:
		_file.store_line(line)
		_file.flush()  # so nothing is lost if the game is stopped or crashes
	_mutex.unlock()

## Catches Godot's own errors and warnings.
class Catcher extends Logger:
	## Called by the engine for each error or warning.
	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		var text := "%s (%s:%d in %s)" % [rationale if rationale != "" else code, file, line, function]
		for trace in script_backtraces:
			if not trace.is_empty():
				text += "\n" + trace.format(4)
		GameLog._error("WARNING" if error_type == ERROR_TYPE_WARNING else "ERROR", text)

## Logs an error or warning, counting repeats.
static func _error(kind: String, text: String) -> void:
	_mutex.lock()
	_seen[text] = _seen.get(text, 0) + 1
	var times: int = _seen[text]
	_mutex.unlock()
	if times <= SAME_ERROR_LIMIT:
		write(kind, text + ("  (further repeats not logged)" if times == SAME_ERROR_LIMIT else ""))
