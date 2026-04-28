extends Resource
class_name CropType

@export var name: String = ""
@export var image: Texture2D # Ícone principal (usado na seleção)

@export_group("Visual Lifecycle")
@export var texture_seedling: Texture2D # Muda
@export var texture_growing: Texture2D  # Média
@export var texture_mature: Texture2D   # Pronta
@export var texture_wilted: Texture2D   # Morrendo/Murcha
@export var texture_dead: Texture2D     # Morta

@export_group("Parameters")
@export var ideal_ph_min: float = 6.0
@export var ideal_ph_max: float = 7.0
@export var ideal_ec_min: float = 1500.0
@export var ideal_ec_max: float = 2000.0
@export var ideal_temp_min: float = 23.0
@export var ideal_temp_max: float = 29.0
@export var growth_time_days: int = 30
@export var description: String = ""
