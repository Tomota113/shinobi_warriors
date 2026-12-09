class_name StateMachine
extends RefCounted
## Machine à états finie gérant les transitions d'un combattant.

var current_name: StringName = &""
var current_state: FighterState = null
var _states: Dictionary = {}


func register(state_name: StringName, state: FighterState) -> void:
	_states[state_name] = state


func start(initial_state: StringName) -> void:
	transition_to(initial_state)


func transition_to(next_name: StringName) -> void:
	if not _states.has(next_name):
		push_warning("StateMachine: état inconnu '%s'" % String(next_name))
		return
	var prev_name: StringName = current_name
	if current_state != null:
		current_state.exit()
	current_name = next_name
	current_state = _states[next_name] as FighterState
	current_state.enter(prev_name)


func physics_update(delta: float) -> void:
	if current_state == null:
		return
	var next_name: StringName = current_state.physics_update(delta)
	if next_name != &"":
		transition_to(next_name)
