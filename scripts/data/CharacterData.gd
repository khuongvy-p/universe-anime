extends Resource
class_name CharacterData
## Data-driven character definition for all anime universes.

enum UniverseId {
	ONE_PIECE,
	BORUTO,
	JUJUTSU_KAISEN,
	BLACK_CLOVER,
	SOLO_LEVELING,
	NARUTO,
	SHADOW_GARDEN
}

@export var character_name: String = "Luffy Gear 5"
@export var universe_id: UniverseId = UniverseId.ONE_PIECE
@export var max_hp: float = 150.0
@export var move_speed: float = 290.0
@export var base_damage: float = 10.0
@export var max_energy: float = 100.0
@export var sprite_frames: SpriteFrames = null
@export var cutin_portrait: Texture2D = null
@export var skill_vfx_scene: PackedScene = null
@export var sound_bank: Dictionary = {}
@export var tint_color: Color = Color.WHITE
@export var ultimate_title: String = "BAJRANG GUN!"
@export var skill_name: String = "Rubber Ray"
@export var attack_speed_base: float = 1.0
@export var dodge_range: float = 220.0
@export var launcher_z: float = 420.0
@export var accent_color: Color = Color(1.0, 0.88, 0.25, 1.0)
@export var assist_character_data: CharacterData = null
