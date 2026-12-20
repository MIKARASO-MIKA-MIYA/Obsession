extends RefCounted

const ATLAS := preload("res://assets/art/redesign/hero_atlas.png")
const STANDING := 0
const INTERACT := 7
const WALK := [1, 2, 5, 4, 6, 3]
const HIP := [208, 207, 211, 211, 208, 207, 210, 208]
const FLOOR := [431, 428, 431, 431, 431, 431, 431, 432]


static func frame(index: int) -> Rect2i:
	var column := index % 4
	var row := index >> 2
	var left := floori(column * 1774.0 / 4)
	var right := floori((column + 1) * 1774.0 / 4)
	return Rect2i(left, 443 * row, right - left, 443)


static func standing_pose(sprite: Sprite2D, index: int) -> void:
	var rect := frame(index)
	sprite.texture = ATLAS
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	sprite.region_rect = rect
	sprite.offset = Vector2(rect.size) * 0.5 - Vector2(HIP[index], FLOOR[index])


const ACTIONS := preload("res://assets/art/redesign/hero_actions.png")
const ACTION_SCALE := 0.89
const REST := 0
const LOWER := 1
const SEATED := 2
const RISE := 3
const PAINT := 4
const PHONE := 5
const ACTION_PIVOTS := [Vector2(258, 495), Vector2(247, 485), Vector2(299, 481),
	Vector2(261, 494), Vector2(225, 496), Vector2(228, 496)]


static func action_pose(sprite: Sprite2D, index: int) -> void:
	sprite.texture = ACTIONS
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	sprite.region_rect = Rect2i(index % 3 * 512, floori(index / 3.0) * 512, 512, 512)
	sprite.offset = Vector2(256, 256) - ACTION_PIVOTS[index]
