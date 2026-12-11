extends RefCounted
class_name ModelPortraitCatalog0222

# Approved concept art can be used for the RPG HUD/dialogue and gallery.
# It is NOT a frame atlas; movement keeps the validated directional sprites.
const DATA_PATH: String = "res://assets/approved_models/manifest.json"
const PLAYER_ID: String = "01_Phuong_Nguyen"
const ROLE_TO_ID: Dictionary = {
	"villager": "02_NPC_Dan_Thuong_Nam",
	"female": "03_NPC_Dan_Thuong_Nu",
	"smith": "04_NPC_Tho_Moc",
	"waiter": "05_NPC_Tieu_Nhi",
	"merchant": "06_NPC_Tiem_Co_Trung",
	"guard": "07_NPC_Ho_Ve",
	"cultivator": "08_NPC_Co_Su",
	"elder": "08_NPC_Co_Su",
	"student": "02_NPC_Dan_Thuong_Nam",
	"hunter": "07_NPC_Ho_Ve",
}

static func all_entries() -> Array:
	if not FileAccess.file_exists(DATA_PATH):
		return []
	var file: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return parsed.get("models", [])
	return []

static func entry_for(model_id: String) -> Dictionary:
	for entry in all_entries():
		if str(entry.get("id", "")) == model_id:
			return entry
	return {}

static func portrait_path(model_id: String) -> String:
	return str(entry_for(model_id).get("portrait", ""))

static func npc_id(info: Dictionary) -> String:
	var id: String = str(info.get("id", ""))
	var name: String = str(info.get("name", ""))
	var role: String = str(info.get("role", "villager"))
	if id.contains("herbalist") or name.contains("Dược sư"):
		return "08_NPC_Co_Su"
	if name.contains("Bích") or name.contains("nữ") or name.contains("cô gái"):
		return "03_NPC_Dan_Thuong_Nu"
	if name.contains("Tiều phu") or name.contains("Thợ mộc"):
		return "04_NPC_Tho_Moc"
	return str(ROLE_TO_ID.get(role, "02_NPC_Dan_Thuong_Nam"))

static func enemy_id(spec: Dictionary) -> String:
	if str(spec.get("kind", "")) == "boss":
		return "11_Thu_Vuong"
	if bool(spec.get("elite", false)):
		return "10_Cuong_Lang"
	return "09_Da_Lang"

static func resource(model_id: String, sheet: bool = false) -> Texture2D:
	var entry: Dictionary = entry_for(model_id)
	var path: String = str(entry.get("sheet" if sheet else "portrait", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D
