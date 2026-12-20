extends RefCounted

const NAME_POOL := ["Vivian", "Bram", "Cora", "Dain", "Eira", "Fael", "Gwen", "Hale"]

class StatBlock:
	var health: float
	var mana: float
	var stamina: float
	
	# 0 - 100
	var strength: int
	# 0 - 100
	var agility: int
	# 0 - 100
	var intelligence: int
	
	var crit_chance: float
	var resistances: PackedFloat32Array

class Item:
	# 0 - 4096
	var id: int
	var name: String
	
	# 0 - 64
	var count: int
	
	# 0 - 8
	var rarity: int
	var stats: StatBlock
	var mods: PackedFloat32Array
	var icon: PackedByteArray

class Objective:
	var text: String
	
	# 0 - 100
	var progress: int
	
	var target: int
	var complete: bool

class Quest:
	# 0 - 16384
	var id: int
	var title: String
	
	# 0 - 20
	var state: int
	var objectives: Array

class Player:
	# uint 64
	var id: int
	var name: String
	var position: Vector3
	var rotation: Quaternion
	var velocity: Vector3
	var stats: StatBlock
	var inventory: Array[Item]
	var quests: Array[Quest]
	var skills: PackedStringArray
	var attribute_points: PackedInt32Array
	var discovered: PackedVector3Array
	
	# 0 - 255
	var flags: int

class Prop:
	# 0 - 65536
	var mesh: int
	var position: Vector3
	var rotation: Quaternion
	var scale: Vector3
	var color: Color
	
	# 0 - 65536
	var material: int

class Chunk:
	# 0 - 256
	var coords: Vector2i
	var tiles: PackedByteArray
	var props: Array[Prop]

class Region:
	var name: String
	var bounds: Rect2i
	
	# 0 - 12
	var biome: int
	var chunks: Array[Chunk]

class World:
	var regions: Array[Region]
	var time_of_day: float
	
	# 0 - 7
	var weather: int
	var regions_discovered: PackedStringArray

class GameSave:
	# uint32
	var version: int
	
	# int64
	var timestamp: int
	var playtime: float
	var player: Player
	var world: World
	var entity_count: int


class Entity:
	# uint64
	var id: int
	
	# 0 - 16
	var kind: int
	var name: String
	var position: Vector3
	var rotation: Quaternion
	var health: float
	var color: Color
	
	# 0 - 255
	var flags: int

	# loot, flattened into two fixed slots so the schema only uses
	# supported field kinds (no nested record array)
	var loot_count: int
	var loot0_id: int
	var loot0_name: String
	var loot0_count: int
	var loot0_rarity: int
	var loot1_id: int
	var loot1_name: String
	var loot1_count: int
	var loot1_rarity: int



# BinaryBase versionsx
class BinaryStatBlock extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("health", ObjectSchema.F32)
			_schema.add_field("mana", ObjectSchema.F32)
			_schema.add_field("stamina", ObjectSchema.F32)
			_schema.add_field("strength", ObjectSchema.U8)
			_schema.add_field("agility", ObjectSchema.U8)
			_schema.add_field("intelligence", ObjectSchema.U8)
			_schema.add_field("crit_chance", ObjectSchema.F32)
			_schema.add_field(
				"resistances",
				ObjectSchema.PACKED_FLOAT32_ARRAY,
				{ "length_kind": BinaryWriter.LENGTH_U8 }
			)
		return _schema


class BinaryItem extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("id", ObjectSchema.U16)
			_schema.add_field("name", ObjectSchema.STRING, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("count", ObjectSchema.U8)
			_schema.add_field("rarity", ObjectSchema.U8)
			# nested StatBlock snapshot
			_schema.add_field("stats", ObjectSchema.VARIANT, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field(
				"mods",
				ObjectSchema.PACKED_FLOAT32_ARRAY,
				{ "length_kind": BinaryWriter.LENGTH_U8 }
			)
			_schema.add_field(
				"icon",
				ObjectSchema.PACKED_BYTE_ARRAY,
				{ "length_kind": BinaryWriter.LENGTH_U16 }
			)
		return _schema


class BinaryObjective extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("text", ObjectSchema.STRING, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("progress", ObjectSchema.U8)
			_schema.add_field("target", ObjectSchema.U16)
			_schema.add_field("complete", ObjectSchema.BOOL)
		return _schema


class BinaryQuest extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("id", ObjectSchema.U16)
			_schema.add_field("title", ObjectSchema.STRING, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("state", ObjectSchema.U8)
			_schema.add_field("objectives", ObjectSchema.ARRAY, { "length_kind": BinaryWriter.LENGTH_U8 })
		return _schema


class BinaryPlayer extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("id", ObjectSchema.U64)
			_schema.add_field("name", ObjectSchema.STRING, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("position", ObjectSchema.VECTOR3)
			_schema.add_field("rotation", ObjectSchema.QUATERNION)
			_schema.add_field("velocity", ObjectSchema.VECTOR3)
			# nested StatBlock snapshot
			_schema.add_field("stats", ObjectSchema.VARIANT, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("inventory", ObjectSchema.ARRAY, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("quests", ObjectSchema.ARRAY, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field(
				"skills",
				ObjectSchema.PACKED_STRING_ARRAY,
				{ "length_kind": BinaryWriter.LENGTH_U8 }
			)
			_schema.add_field(
				"attribute_points",
				ObjectSchema.PACKED_INT32_ARRAY,
				{ "length_kind": BinaryWriter.LENGTH_U8 }
			)
			_schema.add_field(
				"discovered",
				ObjectSchema.PACKED_VECTOR3_ARRAY,
				{ "length_kind": BinaryWriter.LENGTH_U16 }
			)
			_schema.add_field("flags", ObjectSchema.U8)
		return _schema


class BinaryProp extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("mesh", ObjectSchema.U32)
			_schema.add_field("position", ObjectSchema.VECTOR3)
			_schema.add_field("rotation", ObjectSchema.QUATERNION)
			_schema.add_field("scale", ObjectSchema.VECTOR3)
			_schema.add_field("color", ObjectSchema.COLOR)
			_schema.add_field("material", ObjectSchema.U32)
		return _schema


class BinaryChunk extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("coords", ObjectSchema.VECTOR2I)
			_schema.add_field(
				"tiles",
				ObjectSchema.PACKED_BYTE_ARRAY,
				{ "length_kind": BinaryWriter.LENGTH_U16 }
			)
			_schema.add_field("props", ObjectSchema.ARRAY, { "length_kind": BinaryWriter.LENGTH_U16 })
		return _schema


class BinaryRegion extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("name", ObjectSchema.STRING, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("bounds", ObjectSchema.RECT2I)
			_schema.add_field("biome", ObjectSchema.U8)
			_schema.add_field("chunks", ObjectSchema.ARRAY, { "length_kind": BinaryWriter.LENGTH_U16 })
		return _schema


class BinaryWorld extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("regions", ObjectSchema.ARRAY, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("time_of_day", ObjectSchema.F32)
			_schema.add_field("weather", ObjectSchema.U8)
			_schema.add_field(
				"regions_discovered",
				ObjectSchema.PACKED_STRING_ARRAY,
				{ "length_kind": BinaryWriter.LENGTH_U8 }
			)
		return _schema


class BinaryGameSave extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("version", ObjectSchema.U32)
			_schema.add_field("timestamp", ObjectSchema.I64)
			_schema.add_field("playtime", ObjectSchema.F64)
			# nested Player/World snapshots
			_schema.add_field("player", ObjectSchema.VARIANT, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("world", ObjectSchema.VARIANT, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("entity_count", ObjectSchema.U32)
		return _schema


class BinaryEntity extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("id", ObjectSchema.U64)
			_schema.add_field("kind", ObjectSchema.U8)
			_schema.add_field("name", ObjectSchema.STRING, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("position", ObjectSchema.VECTOR3)
			_schema.add_field("rotation", ObjectSchema.QUATERNION)
			_schema.add_field("health", ObjectSchema.F32)
			_schema.add_field("color", ObjectSchema.COLOR)
			_schema.add_field("flags", ObjectSchema.U8)
			# loot flattened into two fixed slots
			_schema.add_field("loot_count", ObjectSchema.U8)
			_schema.add_field("loot0_id", ObjectSchema.U32)
			_schema.add_field("loot0_name", ObjectSchema.STRING, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("loot0_count", ObjectSchema.U8)
			_schema.add_field("loot0_rarity", ObjectSchema.U8)
			_schema.add_field("loot1_id", ObjectSchema.U32)
			_schema.add_field("loot1_name", ObjectSchema.STRING, { "length_kind": BinaryWriter.LENGTH_U8 })
			_schema.add_field("loot1_count", ObjectSchema.U8)
			_schema.add_field("loot1_rarity", ObjectSchema.U8)
		return _schema



# --- benchmark entity helpers ---

const WRITE_MANY_BATCH := 128


func new_entity_record() -> Entity:
	return Entity.new()


func new_base_entity() -> BinaryEntity:
	return BinaryEntity.new()


func _fill_entity_record(record: Entity, index: int) -> void:
	record.id = index + 1000
	record.kind = index & 15
	record.name = NAME_POOL[index & 7]
	record.position = Vector3(index * 0.5, -index * 0.25, index & 0xFF)
	record.rotation = Quaternion(0, 0, 0, 1)
	record.health = 100.0 - (index & 63)
	record.color = Color((index & 7) / 7.0, 0.5, 0.25, 1.0)
	record.flags = index & 0xFF
	record.loot_count = 2
	record.loot0_id = index * 2
	record.loot0_name = "Loot_0"
	record.loot0_count = 1
	record.loot0_rarity = 0
	record.loot1_id = index * 2 + 1
	record.loot1_name = "Loot_1"
	record.loot1_count = 2
	record.loot1_rarity = 1


func _fill_base_entity(entity: BinaryEntity, index: int) -> void:
	entity.id = index + 1000
	entity.kind = index & 15
	entity.name = NAME_POOL[index & 7]
	entity.position = Vector3(index * 0.5, -index * 0.25, index & 0xFF)
	entity.rotation = Quaternion(0, 0, 0, 1)
	entity.health = 100.0 - (index & 63)
	entity.color = Color((index & 7) / 7.0, 0.5, 0.25, 1.0)
	entity.flags = index & 0xFF
	entity.loot_count = 2
	entity.loot0_id = index * 2
	entity.loot0_name = "Loot_0"
	entity.loot0_count = 1
	entity.loot0_rarity = 0
	entity.loot1_id = index * 2 + 1
	entity.loot1_name = "Loot_1"
	entity.loot1_count = 2
	entity.loot1_rarity = 1


func _entity_schema(object_script = null) -> ObjectSchema:
	var schema := ObjectSchema.new()
	schema.add_field("id", ObjectSchema.U64)
	schema.add_field("kind", ObjectSchema.U8)
	schema.add_field("name", ObjectSchema.STRING, { "length_kind": BinaryWriter.LENGTH_U8 })
	schema.add_field("position", ObjectSchema.VECTOR3)
	schema.add_field("rotation", ObjectSchema.QUATERNION)
	schema.add_field("health", ObjectSchema.F32)
	schema.add_field("color", ObjectSchema.COLOR)
	schema.add_field("flags", ObjectSchema.U8)
	# loot flattened into two fixed slots
	schema.add_field("loot_count", ObjectSchema.U8)
	schema.add_field("loot0_id", ObjectSchema.U32)
	schema.add_field("loot0_name", ObjectSchema.STRING, { "length_kind": BinaryWriter.LENGTH_U8 })
	schema.add_field("loot0_count", ObjectSchema.U8)
	schema.add_field("loot0_rarity", ObjectSchema.U8)
	schema.add_field("loot1_id", ObjectSchema.U32)
	schema.add_field("loot1_name", ObjectSchema.STRING, { "length_kind": BinaryWriter.LENGTH_U8 })
	schema.add_field("loot1_count", ObjectSchema.U8)
	schema.add_field("loot1_rarity", ObjectSchema.U8)
	if object_script != null:
		schema.set_object_script(object_script)
	return schema


static var _entity_pool: Array = []
static var _base_entity_pool: Array = []


static func get_entity_pool() -> Array:
	if _entity_pool.is_empty():
		var script = load("res://benchmarks/data.gd")
		var data = script.new()
		_entity_pool.resize(WRITE_MANY_BATCH)
		for i in WRITE_MANY_BATCH:
			_entity_pool[i] = data.new_entity_record()
			data._fill_entity_record(_entity_pool[i], i)
	return _entity_pool


static func get_base_entity_pool() -> Array:
	if _base_entity_pool.is_empty():
		var script = load("res://benchmarks/data.gd")
		var data = script.new()
		_base_entity_pool.resize(WRITE_MANY_BATCH)
		for i in WRITE_MANY_BATCH:
			_base_entity_pool[i] = data.new_base_entity()
			data._fill_base_entity(_base_entity_pool[i], i)
	return _base_entity_pool


# Refill only the hot changing fields. The pool already contains the full
# varied record shape; these fields make every batch's data distinct.
func refill_entity_pool(pool: Array, start_index: int) -> void:
	for i in pool.size():
		var index := start_index + i
		var record: Entity = pool[i]
		record.id = index + 1000
		record.position = Vector3(index * 0.5, -index * 0.25, index & 0xFF)
		record.health = 100.0 - (index & 63)
		record.loot0_id = index * 2
		record.loot1_id = index * 2 + 1


func refill_base_entity_pool(pool: Array, start_index: int) -> void:
	for i in pool.size():
		var index := start_index + i
		var entity: BinaryEntity = pool[i]
		entity.id = index + 1000
		entity.position = Vector3(index * 0.5, -index * 0.25, index & 0xFF)
		entity.health = 100.0 - (index & 63)
		entity.loot0_id = index * 2
		entity.loot1_id = index * 2 + 1


func entity_batch(start_index: int, count: int) -> Array:
	var batch: Array = []
	batch.resize(count)
	for i in count:
		var record := new_entity_record()
		_fill_entity_record(record, start_index + i)
		batch[i] = record
	return batch


func base_entity_batch(start_index: int, count: int) -> Array:
	var batch: Array = []
	batch.resize(count)
	for i in count:
		var entity := new_base_entity()
		_fill_base_entity(entity, start_index + i)
		batch[i] = entity
	return batch


static var _save_cache: Dictionary = { }


static func get_save(size_mib: int):
	if _save_cache.has(size_mib) == false:
		var script = load("res://benchmarks/data.gd")
		_save_cache[size_mib] = script.new()._build_save(size_mib)
	return _save_cache[size_mib]


static func get_state(size_mib: int):
	var save = get_save(size_mib)
	var script = load("res://benchmarks/data.gd")
	return script.new()._to_state(save)


const MIB := 1024 * 1024


func target_bytes(size_mib: int) -> int:
	return size_mib * MIB

func _measure(write: Callable) -> int:
	var writer = BinaryWriter.create_to_memory(0)
	write.call(writer)
	writer.close()
	return writer.get_total_bytes()

func _stat_block(offset: float) -> StatBlock:
	var stats := StatBlock.new()
	stats.health = 100.0 + offset
	stats.mana = 50.0 + offset
	stats.stamina = 75.0 + offset
	stats.strength = 10 + int(offset)
	stats.agility = 8 + int(offset)
	stats.intelligence = 12 + int(offset)
	stats.crit_chance = 0.15
	stats.resistances = PackedFloat32Array([0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7])
	return stats

func _item(id: int, offset: float) -> Item:
	var item := Item.new()
	item.id = id
	item.name = "Item_%02d" % id
	item.count = 1 + (id & 15)
	item.rarity = id & 7
	item.stats = _stat_block(offset)
	item.mods = PackedFloat32Array([0.5, 1.0, 1.5, 2.0])
	item.icon = PackedByteArray([id & 0xFF, (id >> 8) & 0xFF, 0xAA, 0x55])
	return item

func _build_player() -> Player:
	var player := Player.new()
	player.id = 1
	player.name = "PlayerOne"
	player.position = Vector3(12.5, 3.0, -8.25)
	player.rotation = Quaternion(0.0, 0.707, 0.0, 0.707)
	player.velocity = Vector3(0.5, -0.25, 1.5)
	player.stats = _stat_block(0.0)
	player.flags = 0xA5A5
	player.skills = PackedStringArray(["fireball", "heal", "dash", "shield"])
	player.attribute_points = PackedInt32Array([3, 1, 4, 1, 5, 9, 2, 6])
	player.discovered = PackedVector3Array([
		Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9), Vector3(10, 11, 12),
	])
	player.inventory = []
	for i in 8:
		player.inventory.append(_item(100 + i, i * 2.0))
	player.quests = []
	for q in 4:
		var quest := Quest.new()
		quest.id = 500 + q
		quest.title = "Quest_%02d" % q
		quest.state = q & 7
		quest.objectives = []
		for o in 3:
			var objective := Objective.new()
			objective.text = "Objective_%d_%d" % [q, o]
			objective.progress = o
			objective.target = 10
			objective.complete = o == 0
			quest.objectives.append(objective)
		player.quests.append(quest)
	return player

func _build_world() -> World:
	var world := World.new()
	world.time_of_day = 0.75
	world.weather = 2
	world.regions_discovered = PackedStringArray(["greenwood", "ashlands", "mistvale"])
	world.regions = []
	for r in 2:
		var region := Region.new()
		region.name = "Region_%02d" % r
		region.bounds = Rect2i(r * 256, -r * 256, 512, 512)
		region.biome = r + 1
		region.chunks = []
		for c in 2:
			var chunk := Chunk.new()
			chunk.coords = Vector2i(c, r)
			chunk.tiles = PackedByteArray()
			chunk.tiles.resize(256)
			for i in 256:
				chunk.tiles[i] = (r * 31 + c * 17 + i) & 0xFF
			chunk.props = []
			for p in 4:
				var prop := Prop.new()
				prop.mesh = 1000 + p
				prop.position = Vector3(c * 8 + p, r, -p)
				prop.rotation = Quaternion(0, 0, 0, 1)
				prop.scale = Vector3(1, 1, 1)
				prop.color = Color(0.2, 0.4, 0.6, 1.0)
				prop.material = p & 7
				chunk.props.append(prop)
			region.chunks.append(chunk)
		world.regions.append(region)
	return world

func _build_save(size_mib: int) -> GameSave:
	var save := GameSave.new()
	save.version = 3
	save.timestamp = 1750000000
	save.playtime = 12345.5
	save.player = _build_player()
	save.world = _build_world()
	save.entity_count = 1
	var fixed := _measure(func(w): _write_fixed(w, save))
	var one := _measure(func(w): _write_entity(w, 0))
	save.entity_count = maxi((target_bytes(size_mib) - fixed) / maxi(one, 1), 1)
	return save

func _write_stat_block(writer, stats: StatBlock) -> void:
	writer.write_float(stats.health)
	writer.write_float(stats.mana)
	writer.write_float(stats.stamina)
	writer.write_u8(stats.strength)
	writer.write_u8(stats.agility)
	writer.write_u8(stats.intelligence)
	writer.write_float(stats.crit_chance)
	writer.write_packed_float32_array(stats.resistances)

func _write_item(writer, item: Item) -> void:
	writer.write_u16(item.id)
	writer.write_string_utf8(item.name)
	writer.write_u8(item.count)
	writer.write_u8(item.rarity)
	_write_stat_block(writer, item.stats)
	writer.write_packed_float32_array(item.mods)
	writer.write_packed_byte_array(item.icon)

func _write_player(writer, player: Player) -> void:
	writer.write_u64(player.id)
	writer.write_string_utf8(player.name)
	writer.write_vector3(player.position)
	writer.write_quaternion(player.rotation)
	writer.write_vector3(player.velocity)
	_write_stat_block(writer, player.stats)
	writer.write_u16(player.flags)
	writer.write_u8(player.inventory.size())
	for item in player.inventory:
		_write_item(writer, item)
	writer.write_u8(player.quests.size())
	for quest in player.quests:
		writer.write_u16(quest.id)
		writer.write_string_utf8(quest.title)
		writer.write_u8(quest.state)
		writer.write_u8(quest.objectives.size())
		for objective in quest.objectives:
			writer.write_string_utf8(objective.text)
			writer.write_u8(objective.progress)
			writer.write_u16(objective.target)
			writer.write_u8(1 if objective.complete else 0)
	writer.write_packed_string_utf8_array(player.skills)
	writer.write_packed_int32_array(player.attribute_points)
	writer.write_packed_vector3_array(player.discovered)

func _write_entity(writer, index: int) -> void:
	writer.write_u64(index + 1000)
	writer.write_u8(index & 15)
	writer.write_string_utf8(NAME_POOL[index & 7], BinaryWriter.LENGTH_U8)
	writer.write_vector3(Vector3(index * 0.5, -index * 0.25, index & 0xFF))
	writer.write_quaternion(Quaternion(0, 0, 0, 1))
	writer.write_float(100.0 - (index & 63))
	writer.write_color(Color((index & 7) / 7.0, 0.5, 0.25, 1.0))
	writer.write_u8(index & 0xFF)
	writer.write_u8(2)
	for loot in 2:
		writer.write_u32(index * 2 + loot)
		writer.write_string_utf8("Loot_%d" % loot, BinaryWriter.LENGTH_U8)
		writer.write_u8(1 + loot)
		writer.write_u8(loot & 7)

func _write_score(writer, world: World) -> void:
	writer.write_u8(world.regions.size())
	for region in world.regions:
		writer.write_string_utf8(region.name)
		writer.write_rect2i(region.bounds)
		writer.write_u8(region.biome)
		writer.write_u16(region.chunks.size())
		for chunk in region.chunks:
			writer.write_vector2i(chunk.coords)
			writer.write_packed_byte_array(chunk.tiles)
			writer.write_u16(chunk.props.size())
			for prop in chunk.props:
				writer.write_u32(prop.mesh)
				writer.write_vector3(prop.position)
				writer.write_quaternion(prop.rotation)
				writer.write_vector3(prop.scale)
				writer.write_color(prop.color)
				writer.write_u32(prop.material)
	writer.write_float(world.time_of_day)
	writer.write_u8(world.weather)
	writer.write_packed_string_utf8_array(world.regions_discovered)

func _write_fixed(writer, save: GameSave) -> void:
	writer.write_u32(save.version)
	writer.write_u64(save.timestamp)
	writer.write_float(save.playtime)
	_write_player(writer, save.player)
	_write_score(writer, save.world)

func _write_save(writer, save: GameSave) -> void:
	_write_fixed(writer, save)
	for i in save.entity_count:
		_write_entity(writer, i)


func _read_stat_block_fields(reader) -> void:
	reader.read_float()
	reader.read_float()
	reader.read_float()
	reader.read_u8()
	reader.read_u8()
	reader.read_u8()
	reader.read_float()
	reader.read_packed_float32_array()


func _read_item_fields(reader) -> void:
	reader.read_u16()
	reader.read_string_utf8()
	reader.read_u8()
	reader.read_u8()
	_read_stat_block_fields(reader)
	reader.read_packed_float32_array()
	reader.read_packed_byte_array()


func _read_player_fields(reader) -> void:
	reader.read_u64()
	reader.read_string_utf8()
	reader.read_vector3()
	reader.read_quaternion()
	reader.read_vector3()
	_read_stat_block_fields(reader)
	reader.read_u16()
	var inventory_count: int = reader.read_u8()
	for i in inventory_count:
		_read_item_fields(reader)
	var quest_count: int = reader.read_u8()
	for q in quest_count:
		reader.read_u16()
		reader.read_string_utf8()
		reader.read_u8()
		var objective_count: int = reader.read_u8()
		for o in objective_count:
			reader.read_string_utf8()
			reader.read_u8()
			reader.read_u16()
			reader.read_u8()
	reader.read_packed_string_utf8_array()
	reader.read_packed_int32_array()
	reader.read_packed_vector3_array()


func _read_score_fields(reader) -> void:
	var region_count: int = reader.read_u8()
	for r in region_count:
		reader.read_string_utf8()
		reader.read_rect2i()
		reader.read_u8()
		var chunk_count: int = reader.read_u16()
		for c in chunk_count:
			reader.read_vector2i()
			reader.read_packed_byte_array()
			var prop_count: int = reader.read_u16()
			for p in prop_count:
				reader.read_u32()
				reader.read_vector3()
				reader.read_quaternion()
				reader.read_vector3()
				reader.read_color()
				reader.read_u32()
	reader.read_float()
	reader.read_u8()
	reader.read_packed_string_utf8_array()


func _read_fixed_fields(reader) -> void:
	reader.read_u32()
	reader.read_u64()
	reader.read_float()
	_read_player_fields(reader)
	_read_score_fields(reader)


func _read_entity_fields(reader) -> Entity:
	var record := Entity.new()
	record.id = reader.read_u64()
	record.kind = reader.read_u8()
	record.name = reader.read_string_utf8(BinaryWriter.LENGTH_U8)
	record.position = reader.read_vector3()
	record.rotation = reader.read_quaternion()
	record.health = reader.read_float()
	record.color = reader.read_color()
	record.flags = reader.read_u8()
	record.loot_count = reader.read_u8()
	record.loot0_id = reader.read_u32()
	record.loot0_name = reader.read_string_utf8(BinaryWriter.LENGTH_U8)
	record.loot0_count = reader.read_u8()
	record.loot0_rarity = reader.read_u8()
	record.loot1_id = reader.read_u32()
	record.loot1_name = reader.read_string_utf8(BinaryWriter.LENGTH_U8)
	record.loot1_count = reader.read_u8()
	record.loot1_rarity = reader.read_u8()
	return record


func _stat_state(stats: StatBlock) -> Dictionary:
	return {
		"health": stats.health,
		"mana": stats.mana,
		"stamina": stats.stamina,
		"strength": stats.strength,
		"agility": stats.agility,
		"intelligence": stats.intelligence,
		"crit_chance": stats.crit_chance,
		"resistances": stats.resistances,
	}


func _item_state(item: Item) -> Dictionary:
	return {
		"id": item.id,
		"name": item.name,
		"count": item.count,
		"rarity": item.rarity,
		"stats": _stat_state(item.stats),
		"mods": item.mods,
		"icon": item.icon,
	}


func _player_state(player: Player) -> Dictionary:
	var inventory: Array = []
	for item in player.inventory:
		inventory.append(_item_state(item))
	var quests: Array = []
	for quest in player.quests:
		var objectives: Array = []
		for objective in quest.objectives:
			objectives.append({
				"text": objective.text,
				"progress": objective.progress,
				"target": objective.target,
				"complete": objective.complete,
			})
		quests.append({
			"id": quest.id,
			"title": quest.title,
			"state": quest.state,
			"objectives": objectives,
		})
	return {
		"id": player.id,
		"name": player.name,
		"position": player.position,
		"rotation": player.rotation,
		"velocity": player.velocity,
		"stats": _stat_state(player.stats),
		"inventory": inventory,
		"quests": quests,
		"skills": player.skills,
		"attribute_points": player.attribute_points,
		"discovered": player.discovered,
		"flags": player.flags,
	}


func _world_state(world: World) -> Dictionary:
	var regions: Array = []
	for region in world.regions:
		var chunks: Array = []
		for chunk in region.chunks:
			var props: Array = []
			for prop in chunk.props:
				props.append({
					"mesh": prop.mesh,
					"position": prop.position,
					"rotation": prop.rotation,
					"scale": prop.scale,
					"color": prop.color,
					"material": prop.material,
				})
			chunks.append({
				"coords": chunk.coords,
				"tiles": chunk.tiles,
				"props": props,
			})
		regions.append({
			"name": region.name,
			"bounds": region.bounds,
			"biome": region.biome,
			"chunks": chunks,
		})
	return {
		"regions": regions,
		"time_of_day": world.time_of_day,
		"weather": world.weather,
		"regions_discovered": world.regions_discovered,
	}


func _entity_state(index: int) -> Dictionary:
	return {
		"id": index + 1000,
		"kind": index & 15,
		"name": NAME_POOL[index & 7],
		"position": Vector3(index * 0.5, -index * 0.25, index & 0xFF),
		"rotation": Quaternion(0, 0, 0, 1),
		"health": 100.0 - (index & 63),
		"color": Color((index & 7) / 7.0, 0.5, 0.25, 1.0),
		"flags": index & 0xFFFF,
		"loot": [
			[index * 2, "Loot_0", 1, 0],
			[index * 2 + 1, "Loot_1", 2, 1],
		],
	}


func _to_state(save: GameSave) -> Dictionary:
	var entities: Array = []
	entities.resize(save.entity_count)
	for i in save.entity_count:
		entities[i] = _entity_state(i)
	return {
		"version": save.version,
		"timestamp": save.timestamp,
		"playtime": save.playtime,
		"player": _player_state(save.player),
		"world": _world_state(save.world),
		"entity_count": save.entity_count,
		"entities": entities,
	}


func write_json_stream(file: FileAccess, save: GameSave) -> void:
	file.store_string('{"version":')
	file.store_string(JSON.stringify(save.version))
	file.store_string(',"timestamp":')
	file.store_string(JSON.stringify(save.timestamp))
	file.store_string(',"playtime":')
	file.store_string(JSON.stringify(save.playtime))
	file.store_string(',"player":')
	file.store_string(JSON.stringify(_player_state(save.player)))
	file.store_string(',"world":')
	file.store_string(JSON.stringify(_world_state(save.world)))
	file.store_string(',"entity_count":')
	file.store_string(JSON.stringify(save.entity_count))
	file.store_string(',"entities":[')
	for i in save.entity_count:
		if i > 0:
			file.store_string(",")
		file.store_string(JSON.stringify(_entity_state(i)))
	file.store_string(']}')


const STORE_VAR_CHUNK := 4096


func write_store_var_chunked(file: FileAccess, save: GameSave) -> void:
	var header := {
		"version": save.version,
		"timestamp": save.timestamp,
		"playtime": save.playtime,
		"player": _player_state(save.player),
		"world": _world_state(save.world),
		"entity_count": save.entity_count,
	}
	file.store_var(header)
	var start := 0
	while start < save.entity_count:
		var count := mini(STORE_VAR_CHUNK, save.entity_count - start)
		var chunk: Array = []
		chunk.resize(count)
		for j in count:
			chunk[j] = _entity_state(start + j)
		file.store_var(chunk)
		start += count
