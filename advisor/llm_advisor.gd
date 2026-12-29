class_name LlmAdvisor
extends Node
## Asks Claude for advice over the internet. Off unless the player has set the
## ANTHROPIC_API_KEY environment variable, and only when the button is pressed:
## each question costs money on that key. The key is never saved or logged.

## Emitted with the advice when the service replies.
signal answered(reply: Dictionary)
## Emitted with a reason when no advice could be got.
signal failed(why: String)

const MODEL := "claude-haiku-5-5"  ## set IRONAGE_ADVISOR_MODEL to try another
## Instructions sent to the model with each question.
const GUIDE := "res://advisor/ADVISOR_GUIDE.md"

## Address of the message service.
var url := "https://api.anthropic.com/v1/messages"
## True while waiting for a reply.
var busy := false
## Makes the web request.
var _http := HTTPRequest.new()

## Sets up the web request node.
func _ready() -> void:
	_http.timeout = 90.0
	_http.use_threads = true
	add_child(_http)
	_http.request_completed.connect(_on_reply)

## Whether an API key has been set.
static func available() -> bool:
	return OS.get_environment("ANTHROPIC_API_KEY") != ""

## The text of the advisor guide.
static func instructions() -> String:
	return FileAccess.get_file_as_string(GUIDE)

## Sends a city's report to the model.
func ask(report: Dictionary) -> void:
	if busy or not available():
		return
	var model := OS.get_environment("IRONAGE_ADVISOR_MODEL")
	var body := {
		"model": model if model != "" else MODEL,
		"max_tokens": 8000,
		"system": instructions(),
		"messages": [{"role": "user", "content": JSON.stringify(report)}],
		"output_config": {"format": {"type": "json_schema", "schema": Advice.schema()}},
	}
	var headers := PackedStringArray(["content-type: application/json",
		"x-api-key: " + OS.get_environment("ANTHROPIC_API_KEY"), "anthropic-version: 2023-06-01"])
	if _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		failed.emit("could not start the request")
		return
	busy = true

## Turns the service's reply into advice, or reports what went wrong.
func _on_reply(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	if result != HTTPRequest.RESULT_SUCCESS:
		failed.emit("no connection (error %d)" % result)
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if code != 200 or not data is Dictionary:
		var why := ""
		if data is Dictionary and data.get("error") is Dictionary:
			why = str(data.error.get("message", ""))
		failed.emit("the service answered %d. %s" % [code, why.left(200)])
		return
	if data.get("stop_reason") in ["refusal", "max_tokens"]:
		failed.emit("the reply was cut short (%s)" % data.stop_reason)
		return
	var text := ""
	for block: Variant in data.get("content", []):
		if block is Dictionary and block.get("type") == "text":
			text += str(block.get("text", ""))
	var reply := Advice.parse(text)
	if reply.is_empty():
		failed.emit("the reply was not in the expected form")
	else:
		answered.emit(reply)
