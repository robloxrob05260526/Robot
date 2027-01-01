extends Node
## 編譯檢查：載入所有腳本
func _ready() -> void:
	for d in ["engine", "ui", "tests"]:
		for f in DirAccess.get_files_at("res://" + d):
			if f.ends_with(".gd"): load("res://%s/%s" % [d, f])
	get_tree().quit()
