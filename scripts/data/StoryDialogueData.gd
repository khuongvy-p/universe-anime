extends Resource
class_name StoryDialogueData
## Multiverse story dialogue sequence before a Boss battle.

@export var title: String = ""
## Array of Dictionaries: {speaker_name, universe_tag, portrait_texture, side ("left"|"right"), text_line}
@export var lines: Array[Dictionary] = []

