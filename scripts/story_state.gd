extends Node

signal trust_changed(character: String, value: int)
signal flag_changed(flag_name: String, value: Variant)
signal objective_changed(text: String)

var trust_mira: int = 0
var trust_kestrel: int = 0
var trust_vance: int = 0

var seen_beats: Dictionary = {}
var flags: Dictionary = {}
var current_objective: String = "Explore Corner Block or search Mid-City"


func reset() -> void:
	trust_mira = 0
	trust_kestrel = 0
	trust_vance = 0
	seen_beats.clear()
	flags.clear()
	current_objective = "Explore Corner Block or search Mid-City"
	objective_changed.emit(current_objective)


func has_seen(beat_id: String) -> bool:
	return seen_beats.has(beat_id)


func mark_seen(beat_id: String) -> void:
	seen_beats[beat_id] = true


func set_trust(character: String, value: int) -> void:
	match character.to_lower():
		"mira":
			trust_mira = value
		"kestrel":
			trust_kestrel = value
		"vance":
			trust_vance = value
	trust_changed.emit(character, value)


func get_trust(character: String) -> int:
	match character.to_lower():
		"mira":
			return trust_mira
		"kestrel":
			return trust_kestrel
		"vance":
			return trust_vance
		_:
			return 0


func set_flag(flag_name: String, value: Variant) -> void:
	flags[flag_name] = value
	flag_changed.emit(flag_name, value)


func get_flag(flag_name: String, default_value: Variant = false) -> Variant:
	return flags.get(flag_name, default_value)


func set_objective(text: String) -> void:
	current_objective = text
	objective_changed.emit(text)
