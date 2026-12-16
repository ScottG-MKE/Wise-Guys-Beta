extends Node3D
## A spot in the world the player can use with [E].

var prompt = "Use"
var prompt_fn: Callable
var action: Callable
var condition: Callable
var radius = 2.2
var enabled = true
var key = "interact"

func _ready() -> void:
	add_to_group("interactable")

func get_prompt(p) -> String:
	if prompt_fn.is_valid():
		return prompt_fn.call(p)
	return prompt

func can_use(p) -> bool:
	if not enabled:
		return false
	if condition.is_valid():
		return condition.call(p)
	return true

func use(p) -> void:
	if action.is_valid():
		action.call(p)
