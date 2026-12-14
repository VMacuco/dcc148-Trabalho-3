class_name DungeonConfig
extends Resource

@export var room_pool: Array[RoomData] = []
@export var spawn_room: RoomData
@export var exit_room: RoomData

@export_group("Kit")
@export var floor_pieces: Array[KitPiece] = []
@export var ceiling_pieces: Array[KitPiece] = []
@export var wall_pieces: Array[KitPiece] = []
@export var arch_pieces: Array[KitPiece] = []
@export var door_pieces: Array[KitPiece] = []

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
@export var mob_budget := 12
@export var max_mob_per_room := 3
@export var corridor_min_spawn_distance := 16.0
@export var corridor_min_spacing := 6.0
