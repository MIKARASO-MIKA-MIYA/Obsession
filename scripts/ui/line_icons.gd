extends RefCounted

# Small original line icons rasterized at double the logical HUD size.
const SHAPES := {
	"message": [[3,5,21,5,21,16,11,16,6,20,6,16,3,16,3,5], [7,10,17,10]],
	"person": [[7,6,9,3,15,3,17,6,16,10,12,12,8,10,7,6], [3,21,5,16,10,14,14,14,19,16,21,21]],
	"call": [[6,3,10,8,8,11,13,16,16,14,21,18,18,22,13,21,6,15,3,8,6,3]],
	"finance": [[3,21,21,21], [5,17,5,12,9,12,9,17], [11,17,11,8,15,8,15,17], [17,17,17,4,21,4,21,17]],
	"cash": [[6,6,18,6,6,18,18,18], [5,12,19,12], [12,3,12,6], [12,18,12,21]],
	"work": [[6,3,18,3,21,19,3,19,6,3], [5,15,10,9,14,13,17,10,20,14], [12,19,12,22]],
	"lock": [[5,10,19,10,19,21,5,21,5,10], [8,10,8,5,10,3,14,3,16,5,16,10], [12,14,12,17]],
	"tasks": [[5,3,19,3,19,21,5,21,5,3], [8,8,10,10,15,6], [8,14,16,14], [8,17,16,17]],
}


static func make(id: String) -> Texture2D:
	var image := Image.create_empty(48, 48, false, Image.FORMAT_RGBA8)
	for line in SHAPES[id]:
		for index in range(0, line.size() - 2, 2):
			var start := Vector2(line[index], line[index + 1]) * 2
			var finish := Vector2(line[index + 2], line[index + 3]) * 2
			for step in range(ceili(start.distance_to(finish)) + 1):
				var dot := Vector2i(start.move_toward(finish, step).round())
				image.fill_rect(Rect2i(dot - Vector2i.ONE, Vector2i(3, 3)), Color("e5d2a9"))
	return ImageTexture.create_from_image(image)
