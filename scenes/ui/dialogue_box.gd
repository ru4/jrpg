extends Control

var dialogue_data: DialogueData
var current_line: int = 0

func start(data: DialogueData):
	dialogue_data = data
	current_line = 0
	show()
	show_line()

func show_line():
	if current_line < dialogue_data.lines.size():
		$PanelContainer/RichTextLabel.text = dialogue_data.lines[current_line]
	else:
		end()

func _input(event):
	if event.is_action_pressed("interact") and visible:    # or "ui_accept"
		get_viewport().set_input_as_handled()              
		current_line += 1
		if current_line >= dialogue_data.lines.size():
			end()
		else:
			show_line()

func end():
	hide()
	DialogueManager.end_dialogue()
