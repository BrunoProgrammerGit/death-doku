class_name DeathDokuCaseVisualCatalog extends RefCounted

const ASSET_PATHS: Dictionary = {
	"floor.snow.tile_0000": "res://Imagenes/Piso/Nieve/tile_0000.png",
	"floor.snow.tile_0001": "res://Imagenes/Piso/Nieve/tile_0001.png",
	"floor.snow.tile_0002": "res://Imagenes/Piso/Nieve/tile_0002.png",
	"floor.snow.tile_0003": "res://Imagenes/Piso/Nieve/tile_0003.png",
	"floor.snow.tile_0004": "res://Imagenes/Piso/Nieve/tile_0004.png",
	"floor.snow.tile_0005": "res://Imagenes/Piso/Nieve/tile_0005.png",
	"floor.snow.tile_0072": "res://Imagenes/Piso/Nieve/tile_0072.png",
	"floor.snow.tile_0073": "res://Imagenes/Piso/Nieve/tile_0073.png",
	"floor.soil.edge.right": "res://Imagenes/Piso/Piso cafe tierra/bordeder.png",
	"floor.soil.edge.bottom": "res://Imagenes/Piso/Piso cafe tierra/bordeinf.png",
	"floor.soil.edge.left": "res://Imagenes/Piso/Piso cafe tierra/bordeizq.png",
	"floor.soil.edge.top": "res://Imagenes/Piso/Piso cafe tierra/bordesup.png",
	"floor.soil.center": "res://Imagenes/Piso/Piso cafe tierra/centro.png",
	"floor.soil.corner.bottom_right": "res://Imagenes/Piso/Piso cafe tierra/infder.png",
	"floor.soil.corner.bottom_left": "res://Imagenes/Piso/Piso cafe tierra/infizq.png",
	"floor.soil.corner.top_left": "res://Imagenes/Piso/Piso cafe tierra/supizq.png",
	"floor.soil.corner.top_right": "res://Imagenes/Piso/Piso cafe tierra/suprder.png",
	"floor.stone.edge.right": "res://Imagenes/Piso/Piso gris/borde der.png",
	"floor.stone.edge.bottom": "res://Imagenes/Piso/Piso gris/borde inf.png",
	"floor.stone.edge.left": "res://Imagenes/Piso/Piso gris/borde izq.png",
	"floor.stone.edge.top": "res://Imagenes/Piso/Piso gris/borde sup.png",
	"floor.stone.center": "res://Imagenes/Piso/Piso gris/centro.png",
	"floor.stone.corner.bottom_left": "res://Imagenes/Piso/Piso gris/inf izq.png",
	"floor.stone.corner.top_right": "res://Imagenes/Piso/Piso gris/sup der.png",
	"floor.stone.corner.top_left": "res://Imagenes/Piso/Piso gris/supizq.png",
	"floor.grass.edge.right": "res://Imagenes/Piso/Piso pasto/borde der.png",
	"floor.grass.edge.bottom": "res://Imagenes/Piso/Piso pasto/borde inf.png",
	"floor.grass.edge.left": "res://Imagenes/Piso/Piso pasto/borde izq.png",
	"floor.grass.edge.top": "res://Imagenes/Piso/Piso pasto/borde sup.png",
	"floor.grass.center.02": "res://Imagenes/Piso/Piso pasto/centro tierra 2.png",
	"floor.grass.center.03": "res://Imagenes/Piso/Piso pasto/centro tierra 3.png",
	"floor.grass.center.04": "res://Imagenes/Piso/Piso pasto/centro tierra 4.png",
	"floor.grass.center.05": "res://Imagenes/Piso/Piso pasto/centro tierra 5.png",
	"floor.grass.center": "res://Imagenes/Piso/Piso pasto/centro tierra.png",
	"floor.blue.center": "res://Imagenes/Piso/Piso azul/centro.png",
	"floor.grass.corner.bottom_right": "res://Imagenes/Piso/Piso pasto/inf der.png",
	"floor.grass.corner.bottom_left": "res://Imagenes/Piso/Piso pasto/inf izq.png",
	"floor.grass.detail.flowers": "res://Imagenes/Piso/Piso pasto/pasto con flores.png",
	"floor.grass.detail.stones": "res://Imagenes/Piso/Piso pasto/pasto con piedras.png",
	"floor.grass.plain": "res://Imagenes/Piso/Piso pasto/pasto plano.png",
	"floor.grass.texture": "res://Imagenes/Piso/Piso pasto/pasto textura.png",
	"floor.grass.corner.top_right": "res://Imagenes/Piso/Piso pasto/sup der.png",
	"floor.grass.corner.top_left": "res://Imagenes/Piso/Piso pasto/sup izq.png",
	"floor.wood.center": "res://Imagenes/Piso/Piso madera/centro.png",
	"floor.marble.center": "res://Imagenes/Piso/Piso marmol/centro.png",
	"floor.carpet.red": "res://Imagenes/Piso/Piso rojo/centro.png",
	"floor.sand.center": "res://Imagenes/Piso/Arena/centro.png",


	"obstacle.carpet": "res://Imagenes/Obstaculos/Obstaculos/Alfombra.png",
	"obstacle.carpet.double": "res://Imagenes/Obstaculos/Obstaculos/AlfombraDoble.png",
	"obstacle.bush": "res://Imagenes/Obstaculos/Obstaculos/Arbusto.png",
	"obstacle.box": "res://Imagenes/Obstaculos/Obstaculos/Caja.png",
	"obstacle.car": "res://Imagenes/Obstaculos/Obstaculos/Carro.png",
	"obstacle.car.double": "res://Imagenes/Obstaculos/Obstaculos/CarroDoble.png",
	"obstacle.bookcase": "res://Imagenes/Obstaculos/Obstaculos/Estanteria.png",
	"obstacle.statue": "res://Imagenes/Obstaculos/Obstaculos/Estatua.png",
	"obstacle.table": "res://Imagenes/Obstaculos/Obstaculos/Mesa.png",
	"obstacle.table.double": "res://Imagenes/Obstaculos/Obstaculos/MesaDoble.png",
	"obstacle.bed": "res://Imagenes/Obstaculos/Obstaculos/Cama.png",
	"obstacle.plant": "res://Imagenes/Obstaculos/Obstaculos/Planta.png",
	"obstacle.armchair": "res://Imagenes/Obstaculos/Obstaculos/Sillon.png",
	"obstacle.television": "res://Imagenes/Obstaculos/Obstaculos/Tele.png",
	"character.man.hombre1": "res://Imagenes/Personajes/Personajes/Hombrees/Hombre1.png",
	"character.man.hombre2": "res://Imagenes/Personajes/Personajes/Hombrees/Hombre2.png",
	"character.man.hombre3": "res://Imagenes/Personajes/Personajes/Hombrees/Hombre3.png",
	"character.man.hombre4": "res://Imagenes/Personajes/Personajes/Hombrees/Hombre4.png",
	"character.man.hombre5": "res://Imagenes/Personajes/Personajes/Hombrees/Hombre5.png",
	"character.woman.mujer1": "res://Imagenes/Personajes/Personajes/Mujeres/Mujer1.png",
	"character.woman.mujer2": "res://Imagenes/Personajes/Personajes/Mujeres/Mujer2.png",
	"character.woman.mujer3": "res://Imagenes/Personajes/Personajes/Mujeres/Mujer3.png",
	"character.woman.mujer4": "res://Imagenes/Personajes/Personajes/Mujeres/Mujer4.png",
	"character.woman.mujer5": "res://Imagenes/Personajes/Personajes/Mujeres/Mujer5.png"
}

const BACKGROUND_PATHS: Dictionary = {
	"background.home.finca": "res://Imagenes/Fondos/hogar_finca.png",
	"background.office": "res://Imagenes/Fondos/oficina.png",
	"background.work": "res://Imagenes/Fondos/trabajo.png",
	"background.tourist": "res://Imagenes/Fondos/turistico.png"
}

static var _bed_display_texture: AtlasTexture

static func texture_for(asset_id: String) -> Texture2D:
	var normalized_id := asset_id.strip_edges()
	var texture := _load_texture(str(ASSET_PATHS.get(normalized_id, "")))
	if normalized_id == "obstacle.bed" and texture != null:
		return _trim_transparent_bed_margin(texture)
	return texture


static func _trim_transparent_bed_margin(texture: Texture2D) -> Texture2D:
	if _bed_display_texture != null:
		return _bed_display_texture
	var image := texture.get_image()
	if image == null:
		return texture
	var used_rect := image.get_used_rect()
	if used_rect.size.x <= 0 or used_rect.size.y <= 0:
		return texture
	_bed_display_texture = AtlasTexture.new()
	_bed_display_texture.atlas = texture
	_bed_display_texture.region = used_rect
	_bed_display_texture.filter_clip = true
	return _bed_display_texture


static func background_for(asset_id: String) -> Texture2D:
	return _load_texture(str(BACKGROUND_PATHS.get(asset_id.strip_edges(), "")))


static func has_asset(asset_id: String) -> bool:
	return ASSET_PATHS.has(asset_id.strip_edges())


static func _load_texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path) as Texture2D
