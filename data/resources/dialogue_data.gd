class_name DialogueData
extends Resource

## Dialogue sequence container. Canon dialogue is marked is_canon = true; prototype proposals false.

@export var id: String = ""
@export var is_canon: bool = false
@export var lines: Array[Dictionary] = [] # [{ "speaker": String, "text": String, "portrait": String }]
