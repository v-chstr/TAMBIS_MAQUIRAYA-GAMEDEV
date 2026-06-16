extends Node2D
## MapGenerator.gd
## =================================================================
## Dynamically builds a level from an ASCII grid.
##
## Each '#' in the grid places a 3×3 block of 16px tiles (= 48px),
## which matches the scale of the player / enemy sprites.
##
## This avoids scaling the TileMapLayer (which breaks physics) and
## instead uses real tiles with real collision polygons.
##
## Legend:
##   #  = Solid dungeon wall/floor  (3×3 tile block)
##   P  = Player spawn
##   E  = Enemy spawn
##   T  = Trap (spikes)
##   B  = Boss spawn
##   F  = Finish Line
## =================================================================

@export var tilemap_layer: TileMapLayer

## How many 16px tiles each ASCII cell spans in both axes.
const CELL_SIZE: int = 3
## Pixel size of a single tile in the tileset.
const TILE_PX: int = 16
## Effective pixel size of one ASCII cell (3 × 16 = 48).
const TILE_SIZE: int = CELL_SIZE * TILE_PX

const PlayerScene: PackedScene     = preload("res://Scenes/Player.tscn")
const EnemyScene: PackedScene      = preload("res://Scenes/Enemy.tscn")
const BossScene: PackedScene       = preload("res://Scenes/Boss.tscn")
const TrapScene: PackedScene       = preload("res://Scenes/Trap.tscn")
const FinishLineScene: PackedScene = preload("res://Scenes/FinishLine.tscn")

## -------------------------------------------------------------------
## ASCII LEVEL LAYOUT
## -------------------------------------------------------------------
var level_map: Array[String] = [
	"################################################################",
	"################################################################",
	"##                                                            ##",
	"##   P            E                                           ##",
	"##########       ###      ####                                ##",
	"##                                  E                         ##",
	"##                           ###   ###                        ##",
	"##                                                            ##",
	"##          #########                        #####            ##",
	"##                                                            ##",
	"##                          E                        E        ##",
	"##       T T T             ###       #####          ###       ##",
	"##      ########                                              ##",
	"##                                       T T T   B    ####    ##",
	"##                                      #################F    ##",
	"################################################################",
	"################################################################",
]

## 2-D boolean grid at the 16px-tile resolution.
var _tile_grid: Array = []
var _grid_w: int = 0
var _grid_h: int = 0


func _ready() -> void:
	if not tilemap_layer:
		tilemap_layer = get_parent().get_node_or_null("TileMapLayer")
	if not tilemap_layer:
		push_error("MapGenerator: Could not find TileMapLayer!")
		return
	_generate_map()


func _generate_map() -> void:
	var map_rows: int = level_map.size()
	var map_cols: int = level_map[0].length()
	_grid_w = map_cols * CELL_SIZE
	_grid_h = map_rows * CELL_SIZE

	# --- Step 1: build a fine-grained solid grid ----------------------
	_tile_grid.resize(_grid_h)
	for ty in range(_grid_h):
		var row: Array = []
		row.resize(_grid_w)
		row.fill(false)
		_tile_grid[ty] = row

	for ay in range(map_rows):
		var row: String = level_map[ay]
		for ax in range(map_cols):
			if row[ax] == "#":
				for dy in range(CELL_SIZE):
					for dx in range(CELL_SIZE):
						_tile_grid[ay * CELL_SIZE + dy][ax * CELL_SIZE + dx] = true

	# --- Step 2: place tiles with per-tile autotiling -----------------
	for ty in range(_grid_h):
		for tx in range(_grid_w):
			if _tile_grid[ty][tx]:
				var coord: Vector2i = _autotile(tx, ty)
				tilemap_layer.set_cell(Vector2i(tx, ty), 0, coord, 0)

	# --- Step 3: spawn entities at ASCII-cell centres -----------------
	for ay in range(map_rows):
		var row: String = level_map[ay]
		for ax in range(map_cols):
			var cell: String = row[ax]
			var world_pos := Vector2(
				ax * TILE_SIZE + TILE_SIZE * 0.5,
				ay * TILE_SIZE + TILE_SIZE * 0.5 - TILE_SIZE
			)
			match cell:
				"P": _spawn_entity(PlayerScene, world_pos)
				"E": _spawn_entity(EnemyScene, world_pos)
				"T": _spawn_entity(TrapScene, world_pos)
				"B": _spawn_entity(BossScene, world_pos)
				"F": _spawn_entity(FinishLineScene, world_pos)
				" ":
					# Spawn extra enemies on empty tiles above floors in Hard Mode
					if GameManager.difficulty == GameManager.Difficulty.HARD:
						if ay + 1 < map_rows and level_map[ay + 1][ax] == "#":
							if randf() < 0.15: # 15% chance to spawn an extra enemy
								_spawn_entity(EnemyScene, world_pos)


## -------------------------------------------------------------------
## AUTOTILING  (works on the 16px tile grid, not the ASCII grid)
## -------------------------------------------------------------------
func _autotile(tx: int, ty: int) -> Vector2i:
	var up    := _is_tile_solid(tx, ty - 1)
	var down  := _is_tile_solid(tx, ty + 1)
	var left  := _is_tile_solid(tx - 1, ty)
	var right := _is_tile_solid(tx + 1, ty)

	# Centre
	if up and down and left and right:
		return Vector2i(2, 2)
	# Edges
	if not up and down and left and right:
		return Vector2i(2, 1)
	if up and not down and left and right:
		return Vector2i(2, 3)
	if up and down and not left and right:
		return Vector2i(1, 2)
	if up and down and left and not right:
		return Vector2i(3, 2)
	# Corners
	if not up and down and not left and right:
		return Vector2i(1, 1)
	if not up and down and left and not right:
		return Vector2i(3, 1)
	if up and not down and not left and right:
		return Vector2i(1, 3)
	if up and not down and left and not right:
		return Vector2i(3, 3)
	# Thin strips
	if not up and not down and left and right:
		return Vector2i(2, 1)
	if up and down and not left and not right:
		return Vector2i(1, 2)
	# Fallback
	return Vector2i(2, 2)


func _is_tile_solid(tx: int, ty: int) -> bool:
	if tx < 0 or tx >= _grid_w or ty < 0 or ty >= _grid_h:
		return true
	return _tile_grid[ty][tx]


func _spawn_entity(scene: PackedScene, pos: Vector2) -> void:
	var inst := scene.instantiate()
	inst.global_position = pos
	get_parent().call_deferred("add_child", inst)
