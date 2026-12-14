extends GutTest

func before_each() -> void:
	SaveManager.debug_build = true   # no pisar partidas reales

func after_each() -> void:
	SaveManager.delete(3)
	SaveManager.debug_build = false

func test_save_and_load_slot():
	var s := TH.rich_sim()
	s.phase = 3
	var a := TH.free_area(s, 6, 3)
	assert_true(s.place_belt_path([Vector2i(a.x, a.y), Vector2i(a.x + 1, a.y), Vector2i(a.x + 2, a.y)], 1, 0)["ok"])
	TH.run(s, 20)
	assert_true(SaveManager.save(3, s, {"iso": false, "zoom": 1.5}))
	assert_true(SaveManager.exists(3))
	var loaded := SaveManager.load_sim(3, s.db)
	assert_false(loaded.is_empty())
	var s2: Sim = loaded["sim"]
	assert_eq(s2.phase, 3)
	assert_eq(s2.belt_tiles.size(), s.belt_tiles.size())
	assert_eq(loaded["view"]["iso"], false)
	assert_true(float(loaded["saved_unix"]) > 1.0e9)

func test_debug_and_final_saves_are_separate_files():
	SaveManager.debug_build = true
	var p1 := SaveManager.path_of(1)
	SaveManager.debug_build = false
	var p2 := SaveManager.path_of(1)
	assert_ne(p1, p2)

func test_corrupt_file_is_ignored():
	var f := FileAccess.open(SaveManager.path_of(3), FileAccess.WRITE)
	f.store_string("{esto no es json")
	f.close()
	assert_true(SaveManager.read(3).is_empty())
	assert_true(SaveManager.load_sim(3, DB.new()).is_empty())

func test_build_flags_loaded():
	var db := DB.new()
	assert_true(db.build_flags.has("debug_menu"))
