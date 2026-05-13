class_name CombatantStats
extends Resource

# ---------- Identity ----------
@export var name: String = "Unknown"
@export var level: int = 1

# ---------- Core Stats ----------
@export var max_hp: int = 100
@export var current_hp: int = max_hp
@export var speed: int = 10
@export var attack: int = 20
@export var defense: int = 10

# ---------- Magic Stats ----------
@export var max_mp: int = 0
@export var current_mp: int = max_mp
@export var magic_attack: int = 10
@export var magic_defense: int = 10

# ---------- Alternative Resources ----------
# For Sam (uses Stamina)
@export var max_stamina: int = 0
@export var current_stamina: int = max_stamina

# For Alex (uses Ammo)
@export var max_ammo: int = 0
@export var current_ammo: int = max_ammo

# ---------- Rewards (enemies only) ----------
@export var exp_yield: int = 10
@export var gold_yield: int = 5

# ---------- Progression ----------
@export var exp_to_next: int = 50     # for heroes

# ---------- Skills ----------
@export var skills: Array[SkillData] = []   # SkillData resources (placeholder for now)

# ---------- Visual ----------

#the MeshInstance3D in the original model and replace its mesh with the one specified here. This allows us to have a single model for all combatants and just swap out the mesh for different characters.
@export var outfit: PackedScene = null # Path to the mesh resource (e.g., .glb or .tscn) to be loaded at runtime

@export var model: PackedScene       # 3D model (.glb/.tscn)



# Growth per level
@export var growth_hp: int = 0
@export var growth_mp: int = 0
@export var growth_attack: int = 0
@export var growth_defense: int = 0
@export var growth_speed: int = 0
@export var growth_magic_attack: int = 0
@export var growth_magic_defense: int = 0
# Optional – for heroes with stamina/ammo, we will add growth for those later
@export var growth_stamina: int = 0
@export var growth_ammo: int = 0
