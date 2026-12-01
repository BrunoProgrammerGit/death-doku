extends Node

const TranslationCatalog = preload("res://translations/TranslationCatalog.gd")
## Merge the checked-in catalog so desktop exports do not depend on the CSV import cache.
const EXTRA_ES: Dictionary = {
	"MENU_FOOTER": "DEATHDOKU",
	"MENU_PLAY": "JUGAR",
	"MENU_TIMED": "CONTRARRELOJ",
	"MENU_VERSUS": "MODO VERSUS",
	"MENU_OPTIONS": "OPCIONES",
	"UI_CLOSE": "Cerrar",
	"CASES_VERSUS_LOGIN_REQUIRED": "Inicia sesión para entrar al modo Versus. Después volverás aquí para buscar partida.",
	"PROFILE_EDIT": "Editar perfil",
	"PROFILE_NAME": "Nombre visible",
	"PROFILE_AVATAR": "Retrato",
	"PROFILE_DEFAULT_AVATAR": "Predeterminado",
	"PROFILE_PORTRAIT": "Retrato",
	"PROFILE_SAVE": "Guardar cambios",
	"PROFILE_NAME_REQUIRED": "Escribe un nombre para guardar el perfil.",
	"PROFILE_SAVING": "Guardando perfil…",
	"PROFILE_SAVED": "Perfil actualizado.",
	"PROFILE_SAVE_FAILED": "No se pudo guardar el perfil. Revisa tu conexión e inténtalo otra vez.",
	"PROFILE_RANK_PLAYER": "Detective #%s",
	"ADMIN_WINDOW_TITLE": "Administración de casos",
	"ADMIN_SELECT_JSON": "Selecciona un archivo JSON o pega su contenido para publicarlo.",
	"ADMIN_PUBLISH_HEADING": "Publicar un expediente nuevo",
	"ADMIN_PUBLISH_HELP": "Incluye título, una categoría admitida, dificultad, tablero, personajes, pistas y una solución única. Si el servidor rechaza el JSON, aquí verás el detalle para corregirlo.",
	"ADMIN_LOAD_JSON": "Cargar archivo JSON",
	"ADMIN_MANAGE_CASES": "Ver / borrar casos",
	"ADMIN_CASE_CONTENT": "Contenido del caso",
	"ADMIN_JSON_PLACEHOLDER": "Pega aquí el JSON del caso",
	"ADMIN_PUBLISH_CASE": "Publicar caso",
	"ADMIN_MANAGE_TITLE": "Casos publicados",
	"ADMIN_LOADING_CASES": "Cargando casos…",
	"ADMIN_NO_CASES": "No hay casos para mostrar.",
	"ADMIN_RELOAD_CASES": "Actualizar lista",
	"ADMIN_DELETE_CASE": "Borrar",
	"ADMIN_DELETE_TITLE": "Borrar expediente",
	"ADMIN_DELETE_CONFIRM": "¿Seguro que quieres borrar «%s»? Esta acción no se puede deshacer.",
	"ADMIN_DELETE_HELP": "Elige un caso para borrarlo. La operación requiere confirmación y permisos de administrador.",
	"ADMIN_DELETING_CASE": "Borrando caso…",
	"ADMIN_DELETE_SUCCESS": "Caso borrado. Actualizando listas…",
	"ADMIN_DELETE_FAILED": "No se pudo borrar el caso.",
	"ADMIN_LOAD_FAILED": "No se pudieron cargar los casos.",
	"MEDAL_FIRST_WIN": "Primera victoria",
	"MEDAL_DESC_FIRST_WIN": "Resuelve tu primer caso.",
	"MEDAL_WINS_3": "En racha",
	"MEDAL_DESC_WINS_3": "Gana 3 partidas.",
	"MEDAL_WINS_5": "Investigador habitual",
	"MEDAL_DESC_WINS_5": "Gana 5 partidas.",
	"MEDAL_WINS_10": "Veterano",
	"MEDAL_DESC_WINS_10": "Gana 10 partidas.",
	"MEDAL_WINS_25": "Leyenda detectivesca",
	"MEDAL_DESC_WINS_25": "Gana 25 partidas.",
	"MEDAL_XP_100": "Aprendiz",
	"MEDAL_DESC_XP_100": "Alcanza 100 XP.",
	"MEDAL_XP_250": "Agudo observador",
	"MEDAL_DESC_XP_250": "Alcanza 250 XP.",
	"MEDAL_XP_500": "Mente brillante",
	"MEDAL_DESC_XP_500": "Alcanza 500 XP.",
	"MEDAL_XP_1000": "Experto",
	"MEDAL_DESC_XP_1000": "Alcanza 1000 XP.",
	"MEDAL_STREAK_3": "Tres días de casos",
	"MEDAL_DESC_STREAK_3": "Mantén una racha de 3 días.",
	"MEDAL_STREAK_7": "Semana de detective",
	"MEDAL_DESC_STREAK_7": "Mantén una racha de 7 días.",
	"ADMIN_CASES_BUTTON": "Administrar casos",
	"ADMIN_FILE_DIALOG_TITLE": "Seleccionar expediente JSON",
	"ADMIN_JSON_FILES": "Archivos JSON",
	"ADMIN_FILE_NOT_FOUND": "No se encontró el archivo seleccionado.",
	"ADMIN_FILE_READ_FAILED": "No se pudo leer el archivo seleccionado.",
	"ADMIN_FILE_LOADED": "Archivo cargado. Revisa el contenido antes de publicarlo.",
	"ADMIN_INVALID_JSON": "El contenido debe ser un objeto JSON válido.",
	"ADMIN_PUBLISHING": "Publicando y validando el expediente…",
	"ADMIN_PUBLISHED": "Caso publicado correctamente: %s"
}
const EXTRA_EN: Dictionary = {
	"MENU_FOOTER": "DEATHDOKU",
	"MENU_PLAY": "PLAY",
	"MENU_TIMED": "TIMED",
	"MENU_VERSUS": "VERSUS MODE",
	"MENU_OPTIONS": "OPTIONS",
	"UI_CLOSE": "Close",
	"CASES_VERSUS_LOGIN_REQUIRED": "Sign in to enter Versus mode. You will return here to find a match.",
	"PROFILE_EDIT": "Edit profile",
	"PROFILE_NAME": "Display name",
	"PROFILE_AVATAR": "Portrait",
	"PROFILE_DEFAULT_AVATAR": "Default",
	"PROFILE_PORTRAIT": "Portrait",
	"PROFILE_SAVE": "Save changes",
	"PROFILE_NAME_REQUIRED": "Enter a name to save your profile.",
	"PROFILE_SAVING": "Saving profile…",
	"PROFILE_SAVED": "Profile updated.",
	"PROFILE_SAVE_FAILED": "Could not save your profile. Check your connection and try again.",
	"PROFILE_RANK_PLAYER": "Detective #%s",
	"ADMIN_WINDOW_TITLE": "Case administration",
	"ADMIN_SELECT_JSON": "Choose a JSON file or paste its content to publish a case.",
	"ADMIN_PUBLISH_HEADING": "Publish a new case file",
	"ADMIN_PUBLISH_HELP": "Include a title, supported category, difficulty, board, characters, clues, and one unique solution. If the server rejects the JSON, the details will appear here.",
	"ADMIN_LOAD_JSON": "Load JSON file",
	"ADMIN_MANAGE_CASES": "View / delete cases",
	"ADMIN_CASE_CONTENT": "Case content",
	"ADMIN_JSON_PLACEHOLDER": "Paste the case JSON here",
	"ADMIN_PUBLISH_CASE": "Publish case",
	"ADMIN_MANAGE_TITLE": "Published cases",
	"ADMIN_LOADING_CASES": "Loading cases…",
	"ADMIN_NO_CASES": "There are no cases to show.",
	"ADMIN_RELOAD_CASES": "Refresh list",
	"ADMIN_DELETE_CASE": "Delete",
	"ADMIN_DELETE_TITLE": "Delete case file",
	"ADMIN_DELETE_CONFIRM": "Are you sure you want to delete “%s”? This cannot be undone.",
	"ADMIN_DELETE_HELP": "Choose a case to delete. This action requires confirmation and administrator access.",
	"ADMIN_DELETING_CASE": "Deleting case…",
	"ADMIN_DELETE_SUCCESS": "Case deleted. Refreshing lists…",
	"ADMIN_DELETE_FAILED": "The case could not be deleted.",
	"ADMIN_LOAD_FAILED": "Cases could not be loaded.",
	"MEDAL_FIRST_WIN": "First win",
	"MEDAL_DESC_FIRST_WIN": "Solve your first case.",
	"MEDAL_WINS_3": "On a roll",
	"MEDAL_DESC_WINS_3": "Win 3 matches.",
	"MEDAL_WINS_5": "Regular investigator",
	"MEDAL_DESC_WINS_5": "Win 5 matches.",
	"MEDAL_WINS_10": "Veteran",
	"MEDAL_DESC_WINS_10": "Win 10 matches.",
	"MEDAL_WINS_25": "Detective legend",
	"MEDAL_DESC_WINS_25": "Win 25 matches.",
	"MEDAL_XP_100": "Apprentice",
	"MEDAL_DESC_XP_100": "Reach 100 XP.",
	"MEDAL_XP_250": "Keen observer",
	"MEDAL_DESC_XP_250": "Reach 250 XP.",
	"MEDAL_XP_500": "Brilliant mind",
	"MEDAL_DESC_XP_500": "Reach 500 XP.",
	"MEDAL_XP_1000": "Expert",
	"MEDAL_DESC_XP_1000": "Reach 1000 XP.",
	"MEDAL_STREAK_3": "Three days of cases",
	"MEDAL_DESC_STREAK_3": "Keep a 3-day streak.",
	"MEDAL_STREAK_7": "Detective week",
	"MEDAL_DESC_STREAK_7": "Keep a 7-day streak.",
	"ADMIN_CASES_BUTTON": "Manage cases",
	"ADMIN_FILE_DIALOG_TITLE": "Select case JSON",
	"ADMIN_JSON_FILES": "JSON files",
	"ADMIN_FILE_NOT_FOUND": "The selected file was not found.",
	"ADMIN_FILE_READ_FAILED": "The selected file could not be read.",
	"ADMIN_FILE_LOADED": "File loaded. Review it before publishing.",
	"ADMIN_INVALID_JSON": "The content must be a valid JSON object.",
	"ADMIN_PUBLISHING": "Publishing and validating the case…",
	"ADMIN_PUBLISHED": "Case published successfully: %s"
}

func _ready() -> void:
	var es := Translation.new()
	es.locale = "es"
	var en := Translation.new()
	en.locale = "en"
	# Keep every existing translation and merge the late-added keys into it.
	for source: Translation in TranslationServer.get_translations():
		if source.locale.begins_with("es"):
			_merge_translation(source, es)
			TranslationServer.remove_translation(source)
		elif source.locale.begins_with("en"):
			_merge_translation(source, en)
			TranslationServer.remove_translation(source)
	_merge_extra(TranslationCatalog.ES, es)
	_merge_extra(TranslationCatalog.EN, en)
	_merge_extra(EXTRA_ES, es)
	_merge_extra(EXTRA_EN, en)
	TranslationServer.add_translation(es)
	TranslationServer.add_translation(en)


func _merge_translation(source: Translation, target: Translation) -> void:
	for key: String in source.get_message_list():
		var message_key := StringName(key)
		target.add_message(message_key, source.get_message(message_key))


func _merge_extra(extra: Dictionary, target: Translation) -> void:
	for key: String in extra:
		target.erase_message(StringName(key))
		target.add_message(StringName(key), StringName(extra[key]))
