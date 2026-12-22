class_name QuizQuestionData
extends Resource

## Data definition for a single Samsung gamification trivia question.

@export var id: String = ""
@export var topic: String = "Samsung"
@export_multiline var question: String = ""
@export var options: PackedStringArray = PackedStringArray()
@export var correct_index: int = 0
@export_multiline var explanation: String = ""
