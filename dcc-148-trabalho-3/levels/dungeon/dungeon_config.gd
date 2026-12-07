class_name DungeonConfig
extends Resource

@export var room_pool: Array[RoomData] = []
@export var spawn_room: RoomData
@export var exit_room: RoomData

@export_group("Kit")
@export var floor_scene: PackedScene
@export var ceiling_scene: PackedScene
@export var wall_scene: PackedScene
@export var arch_wall_scene: PackedScene
@export var door_scene: PackedScene

@export_group("Grid")
@export var unit_meters := 4.0
@export var wall_height := 4.0
@export var area := Vector2i(24, 24)     ## em células
@export var min_leaf := 6
@export var margin := 1
@export var min_rooms := 5
@export var max_rooms := 8
@export var extra_loops := 2

@export_group("Mobs")
@export var mob_scene: PackedScene
@export var spawn_chance := 0.8

@export_group("Correção de pivô (espaço local da peça)")
@export var floor_offset := Vector3.ZERO
@export var ceiling_offset := Vector3.ZERO
@export var wall_offset := Vector3.ZERO
@export var arch_offset := Vector3.ZERO
@export var door_offset := Vector3.ZERO
