extends Resource
class_name SoulOrbData
## Upgrade orb awarded from RewardChest after clearing a dungeon room.

enum EffectType {
	DAMAGE_UP,
	ENERGY_REGEN_UP,
	COMBO3_SHOCKWAVE,
	DASH_LIGHTNING,
	HEAL_PERCENT,
	ATTACK_SPEED_UP
}

@export var id: String = ""
@export var title: String = ""
@export var description: String = ""
@export var effect_type: EffectType = EffectType.DAMAGE_UP
@export var value: float = 0.25
@export var orb_color: Color = Color(0.4, 0.85, 1.0, 1.0)

