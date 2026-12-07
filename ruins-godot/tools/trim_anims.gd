# Keeps only the hero clips the demo plays (a list file, one name a line) in assets/anims/hero_anims.res. Used by
# tools/build_web.py on its copy of the project, to keep the browser download small.
#   godot --headless --path <copy> --script res://tools/trim_anims.gd -- <keep.txt>
extends SceneTree


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var keep := {}
	for line in FileAccess.get_file_as_string(args[0]).split("\n"):
		if line.strip_edges() != "":
			keep[line.strip_edges()] = true
	var path := "res://assets/anims/hero_anims.res"
	var lib: AnimationLibrary = load(path)
	var before := lib.get_animation_list().size()
	for n in lib.get_animation_list():
		if not keep.has(String(n)):
			lib.remove_animation(n)
	var err := ResourceSaver.save(lib, path, ResourceSaver.FLAG_COMPRESS)
	print("trim_anims: %d -> %d clips (err %d)" % [before, lib.get_animation_list().size(), err])
	quit()
