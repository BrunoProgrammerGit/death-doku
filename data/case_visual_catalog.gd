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
	"floor.grass.corner.bottom_right": "res://Imagenes/Piso/Piso pasto/inf der.png",
	"floor.grass.corner.bottom_left": "res://Imagenes/Piso/Piso pasto/inf izq.png",
	"floor.grass.detail.flowers": "res://Imagenes/Piso/Piso pasto/pasto con flores.png",
	"floor.grass.detail.stones": "res://Imagenes/Piso/Piso pasto/pasto con piedras.png",
	"floor.grass.plain": "res://Imagenes/Piso/Piso pasto/pasto plano.png",
	"floor.grass.texture": "res://Imagenes/Piso/Piso pasto/pasto textura.png",
	"floor.grass.corner.top_right": "res://Imagenes/Piso/Piso pasto/sup der.png",
	"floor.grass.corner.top_left": "res://Imagenes/Piso/Piso pasto/sup izq.png",
	"obstacle.target.shooting": "res://Imagenes/Obstaculos/diana de tiro.png",
	"obstacle.honeycomb": "res://Imagenes/Obstaculos/panal de abejas.png",
	"obstacle.animal.spider": "res://Imagenes/Obstaculos/Animales/araña.png",
	"obstacle.animal.chicken": "res://Imagenes/Obstaculos/Animales/gallina.png",
	"obstacle.animal.bat": "res://Imagenes/Obstaculos/Animales/murcielago.png",
	"obstacle.animal.sheep": "res://Imagenes/Obstaculos/Animales/oveja.png",
	"obstacle.animal.mouse": "res://Imagenes/Obstaculos/Animales/raton.png",
	"obstacle.animal.cow": "res://Imagenes/Obstaculos/Animales/vaca.png",
	"obstacle.tree.tile_0028": "res://Imagenes/Obstaculos/Arboles/tile_0028.png",
	"obstacle.tree.tile_0070": "res://Imagenes/Obstaculos/Arboles/tile_0070.png",
	"obstacle.tree.tile_0071": "res://Imagenes/Obstaculos/Arboles/tile_0071.png",
	"obstacle.tree.tile_0078": "res://Imagenes/Obstaculos/Arboles/tile_0078.png",
	"obstacle.wheelbarrow.tile_0057": "res://Imagenes/Obstaculos/Carretilla/tile_0057.png",
	"obstacle.car.corner.bottom_right": "res://Imagenes/Obstaculos/Carro/infder.png",
	"obstacle.car.corner.bottom_left": "res://Imagenes/Obstaculos/Carro/infizq.png",
	"obstacle.car.tile_0124": "res://Imagenes/Obstaculos/Carro/tile_0124.png",
	"obstacle.car.tile_0125": "res://Imagenes/Obstaculos/Carro/tile_0125.png",
	"obstacle.snowman.tile_0069": "res://Imagenes/Obstaculos/Muñeco de nieve/tile_0069.png",
	"obstacle.well.tile_0104": "res://Imagenes/Obstaculos/Pozo/tile_0104.png",
	"character.man.tile_0070": "res://Imagenes/Personajes/hombres/tile_0070.png",
	"character.man.tile_0084": "res://Imagenes/Personajes/hombres/tile_0084.png",
	"character.man.tile_0085": "res://Imagenes/Personajes/hombres/tile_0085.png",
	"character.man.tile_0086": "res://Imagenes/Personajes/hombres/tile_0086.png",
	"character.man.tile_0087": "res://Imagenes/Personajes/hombres/tile_0087.png",
	"character.man.tile_0088": "res://Imagenes/Personajes/hombres/tile_0088.png",
	"character.man.tile_0097": "res://Imagenes/Personajes/hombres/tile_0097.png",
	"character.man.tile_0098": "res://Imagenes/Personajes/hombres/tile_0098.png",
	"character.man.tile_0108": "res://Imagenes/Personajes/hombres/tile_0108.png",
	"character.man.tile_0112": "res://Imagenes/Personajes/hombres/tile_0112.png",
	"character.man.tile_0120": "res://Imagenes/Personajes/hombres/tile_0120.png",
	"character.man.tile_0121": "res://Imagenes/Personajes/hombres/tile_0121.png",
	"character.woman.tile_0082": "res://Imagenes/Personajes/mujeres/tile_0082.png",
	"character.woman.tile_0099": "res://Imagenes/Personajes/mujeres/tile_0099.png",
	"character.woman.tile_0100": "res://Imagenes/Personajes/mujeres/tile_0100.png",
	"character.woman.tile_0108": "res://Imagenes/Personajes/mujeres/tile_0108.png"
}

const BACKGROUND_PATHS: Dictionary = {
	"background.home.finca": "res://Imagenes/Fondos/hogar_finca.png",
	"background.office": "res://Imagenes/Fondos/oficina.png",
	"background.work": "res://Imagenes/Fondos/trabajo.png",
	"background.tourist": "res://Imagenes/Fondos/turistico.png"
}


static func texture_for(asset_id: String) -> Texture2D:
	return _load_texture(str(ASSET_PATHS.get(asset_id.strip_edges(), "")))


static func background_for(asset_id: String) -> Texture2D:
	return _load_texture(str(BACKGROUND_PATHS.get(asset_id.strip_edges(), "")))


static func has_asset(asset_id: String) -> bool:
	return ASSET_PATHS.has(asset_id.strip_edges())


static func _load_texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path) as Texture2D
