extends Logger
## Counts engine and script errors, so a test can never pass over one silently.
var count := 0


func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor: bool, type: int, _trace: Array[ScriptBacktrace]) -> void:
	if type != ERROR_TYPE_WARNING:
		count += 1
