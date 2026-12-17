extends Node

var failed := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
	print("[subs] ", "PASS " if ok else "FAIL ", what)


func _ready() -> void:
	GLSettings.values["subtitles"] = true
	GLVO.reset_match()
	var subs: Node = GLVO._subtitles
	var label: RichTextLabel = subs.get("_label")
	GLBus.vo_line_started.emit(&"A", &"OPR", "First", 2.0)
	GLBus.vo_line_started.emit(&"A", &"OPR", "First", 2.0)
	GLBus.vo_line_started.emit(&"B", &"DUT", "Second", 0.1)
	GLBus.vo_line_started.emit(&"B", &"DUT", "Second", 0.1)
	GLBus.vo_line_started.emit(&"B", &"DUT", "Third", 2.0)
	subs.call("_process", 1.9)
	_check(label.visible and "First" in label.text and label.get_parent().get_child_count() == 1, "one visible line")
	subs.call("_process", 0.2)
	GLBus.vo_line_started.emit(&"A", &"OPR", "First", 2.0)
	subs.call("_process", 1.0)
	_check("Second" in label.text, "queue order and readable minimum")
	subs.call("_process", 0.3)
	_check("Third" in label.text, "exchange parts sharing an id")
	subs.call("_process", 2.1)
	_check(not label.visible, "no duplicates")
	GLVO.reset_match()
	GLBus.vo_line_started.emit(&"A", &"OPR", "First", 2.0)
	_check(label.visible and "First" in label.text, "new match")
	GLVO.stop_all()
	_check(not label.visible, "cleared")
	print("[subs] RESULT ", "PASS" if not failed else "FAIL")
	get_tree().quit(failed)
