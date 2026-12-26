extends Resource
class_name SoulOrbData
## Upgrade orb awarded after clearing a dungeon zone (16 real synergy orbs across 3 rarities).

enum EffectType {
	DAMAGE_UP,
	ENERGY_REGEN_UP,
	COMBO3_SHOCKWAVE,
	DASH_LIGHTNING,
	HEAL_PERCENT,
	ATTACK_SPEED_UP,
	MAX_HP_UP,
	LEECH_ON_HIT,
	CRIT_CHANCE,
	ARMOR_BREAK_UP,
	GUARD_EXPLOSION,
	VANISH_COUNTER_BOOST,
	STYLE_DMG_BOOST,
	LAUNCHER_BONUS,
	EXECUTE_BONUS,
	ESSENCE_MULT,
}

@export var id: String = ""
@export var title: String = ""
@export var description: String = ""
@export var effect_type: EffectType = EffectType.DAMAGE_UP
@export var value: float = 0.25
@export var rarity: int = 0 # 0=Thường, 1=Hiếm, 2=Huyền thoại
@export var orb_color: Color = Color(0.4, 0.85, 1.0, 1.0)

