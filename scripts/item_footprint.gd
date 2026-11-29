extends RefCounted

static var _rectangles: Dictionary = {}
static var _rotations: Dictionary = {}

static func rows(size: Vector2i, shape: Array, rotated: bool) -> Array:
	if shape.is_empty():
		var dimensions := Vector2i(size.y,size.x) if rotated else size
		if not _rectangles.has(dimensions):
			var rectangle: Array = []
			rectangle.resize(dimensions.y)
			rectangle.fill((1 << dimensions.x)-1)
			rectangle.make_read_only()
			_rectangles[dimensions]=rectangle
		return _rectangles[dimensions]
	if not rotated:return shape
	var key := [size,shape]
	if not _rotations.has(key):
		var turned: Array = []
		turned.resize(size.x)
		turned.fill(0)
		for y in range(size.y):
			for x in range(size.x):
				if contains(shape,Vector2i(x,y)):
					turned[x]|=1 << (size.y-1-y)
		turned.make_read_only()
		_rotations[key]=turned
	return _rotations[key]

static func contains(shape: Array, cell: Vector2i) -> bool:
	return cell.y>=0 and cell.y<shape.size() and cell.x>=0 and (int(shape[cell.y]) & (1 << cell.x))!=0

static func area(shape: Array) -> int:
	var cells := 0
	for row: int in shape:
		var occupied := row
		while occupied>0:
			cells+=1
			occupied&=occupied-1
	return cells

static func intersects(first: Array, origin: Vector2i, second: Array, destination: Vector2i) -> bool:
	var shift := destination.x-origin.x
	for y in range(maxi(origin.y,destination.y),mini(origin.y+first.size(),destination.y+second.size())):
		var mask := int(second[y-destination.y])
		mask=mask << shift if shift>=0 else mask >> -shift
		if (int(first[y-origin.y]) & mask)!=0:
			return true
	return false

static func clear_at(shape: Array, cell: Vector2i, occupied: Variant) -> bool:
	for y in range(shape.size()):
		var row := cell.y+y
		var mask := int(occupied.get(row,0)) if occupied is Dictionary else int(occupied[row])
		if (mask & (int(shape[y]) << cell.x))!=0:
			return false
	return true

static func stamp(shape: Array, cell: Vector2i, occupied: Variant) -> void:
	for y in range(shape.size()):
		var row := cell.y+y
		var mask := int(occupied.get(row,0)) if occupied is Dictionary else int(occupied[row])
		occupied[row]=mask | (int(shape[y]) << cell.x)
