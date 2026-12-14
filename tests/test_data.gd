extends GutTest

var db: DB

func before_each():
	db = DB.new()

func test_batch_plate():
	var r: Dictionary = db.recipes["plate"]
	assert_eq(r["batch_in"], {"iron_ingot": 3})
	assert_eq(r["batch_out"], {"plate": 2})
	assert_almost_eq(float(r["cycle"]), 6.0, 0.001)

func test_batch_smelter():
	var r: Dictionary = db.recipes["smelt_iron"]
	assert_eq(r["batch_in"], {"iron_ore": 1})
	assert_almost_eq(float(r["cycle"]), 2.0, 0.001)

func test_batch_computer_fraction():
	var r: Dictionary = db.recipes["computer"]
	assert_eq(r["batch_out"], {"computer": 5})
	assert_almost_eq(float(r["cycle"]), 120.0, 0.001)

func test_all_recipe_rates_preserved():
	for id in db.recipe_ids:
		var r: Dictionary = db.recipes[id]
		for it in r["outputs"]:
			var per_min: float = float(r["batch_out"][it]) * 60.0 / float(r["cycle"])
			assert_almost_eq(per_min, float(r["outputs"][it]), 0.01, "%s/%s" % [id, it])

func test_references_exist():
	for id in db.recipe_ids:
		for it in db.recipes[id]["inputs"]:
			assert_true(db.items.has(it), it)
	for m in db.milestones:
		for it in m["delivery"]:
			assert_true(db.items.has(it), it)
	for o in db.objectives:
		for it in o["reward"]:
			assert_true(db.items.has(it), it)
		if o["type"] == "build":
			assert_true(db.buildings.has(o["params"]["type"]))

func test_phases():
	assert_eq(db.milestones.size(), 8)
	assert_eq(db.last_phase, 7)
	for p in range(8):
		assert_gt(db.objectives_of(p).size(), 2, "fase %d" % p)
