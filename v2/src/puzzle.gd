class_name Puzzle
extends Ui
signal done(ok: bool)
func start(_kind: String, _args: Array) -> void:
	done.emit.call_deferred(true)
