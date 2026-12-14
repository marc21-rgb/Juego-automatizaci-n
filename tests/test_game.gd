extends GutTest

func test_new_game_state():
	var s := Sim.new(DB.new(), 77)
	s.new_game()
	assert_eq(s.phase, 0)
	assert_eq(int(s.stock["plate"]), 50)
	assert_eq(int(s.stock["rod"]), 50)
	assert_not_null(s.blds.get(s.base_id))

func test_world_has_resources_near_base():
	var s := Sim.new(DB.new(), 77)
	s.new_game()
	var iron_near := 0
	for n in s.nodes:
		if n["res"] == "iron_ore" and maxi(absi(int(n["x"]) - 100), absi(int(n["y"]) - 100)) <= 12:
			iron_near += 1
	assert_gt(iron_near, 0)
	var trees := 0
	for t in range(K.N * K.N):
		if s.forest[t] == 1:
			var x := t % K.N
			var y := t / K.N
			if maxi(absi(x - 100), absi(y - 100)) <= 14:
				trees += 1
	assert_gt(trees, 5)

func test_same_seed_same_world():
	var a := Sim.new(DB.new(), 99)
	a.new_game()
	var b := Sim.new(DB.new(), 99)
	b.new_game()
	assert_eq(a.nodes.size(), b.nodes.size())
	assert_eq(a.nodes[3]["x"], b.nodes[3]["x"])
	for i in range(a.nodes.size()):
		assert_eq(a.nodes[i]["x"], b.nodes[i]["x"], "x del yacimiento %d" % i)
		assert_eq(a.nodes[i]["purity"], b.nodes[i]["purity"], "pureza del yacimiento %d" % i)
	assert_eq(a.forest, b.forest, "mismo bosque")

func test_locked_building_rejected():
	var s := Sim.new(DB.new(), 77)
	s.new_game()
	var r := s.place("assembler", 50, 50)
	assert_false(r["ok"])

func test_cannot_build_on_node_or_trees():
	var s := TH.rich_sim()
	var node := TH.iron_node(s)
	var r := s.place("smelter", int(node["x"]), int(node["y"]))
	assert_false(r["ok"])
	for t in range(K.N * K.N):
		if s.forest[t] == 1:
			var q := s.place("smelter", t % K.N, t / K.N)
			assert_false(q["ok"])
			break

func test_woodcutter_needs_trees():
	var s := TH.rich_sim()
	assert_false(s.place("woodcutter", 20, 20)["ok"])
	var ok := false
	for t in range(K.N * K.N):
		if s.forest[t] == 1:
			var x := t % K.N
			var y := t / K.N
			for dx in range(-2, 4):
				for dy in range(-2, 4):
					if not ok and s.place("woodcutter", x + dx, y + dy)["ok"]:
						ok = true
			if ok:
				break
	assert_true(ok)

func test_demolish_refunds_100_percent_and_undo():
	var s := Sim.new(DB.new(), 77)
	s.new_game()
	var before := s.stock.duplicate()
	var r := s.place("constructor", 60, 60)
	assert_true(r["ok"], str(r["msg"]))
	assert_eq(int(s.stock["plate"]), int(before["plate"]) - 8)
	s.demolish_at(60, 60)
	assert_eq(s.stock["plate"], before["plate"])
	assert_eq(s.stock["rod"], before["rod"])
	s.undo()
	assert_not_null(s.building_at(60, 60))
	s.undo()
	assert_null(s.building_at(60, 60))
	assert_eq(s.stock["plate"], before["plate"])

func test_base_cannot_be_demolished():
	var s := Sim.new(DB.new(), 77)
	s.new_game()
	assert_false(s.demolish_at(99, 99)["ok"])

func test_objective_progress_and_reward():
	var s := Sim.new(DB.new(), 5)
	s.new_game()
	s.set_gather("wood")
	TH.run(s, 900)
	assert_gte(s.obj_idx, 1, "objetivo de madera completado")
	assert_gt(int(s.stock["plate"]), 50)

func test_phase_completion_and_upgrade():
	var s := Sim.new(DB.new(), 5)
	s.new_game()
	s.deliv_phase = {"plate": 50, "rod": 50}
	TH.run(s, 20)
	assert_true(s.awaiting_choice)
	assert_eq(s.offer.size(), 3)
	var up: String = s.offer[0]
	assert_true(s.choose_upgrade(up))
	assert_eq(s.phase, 1)
	assert_true(s.is_unlocked("splitter"))
	assert_false(s.is_unlocked("assembler"))
	assert_eq(s.upgrades_taken.size(), 1)

func test_every_upgrade_choice_is_valid():
	var db := DB.new()
	for id in db.upgrade_ids:
		var s := Sim.new(db, 5)
		s.new_game()
		s.deliv_phase = {"plate": 50, "rod": 50}
		TH.run(s, 20)
		s.offer = [id, db.upgrade_ids[0], db.upgrade_ids[1]]
		assert_true(s.choose_upgrade(id), id)

func test_victory_on_last_phase():
	var s := TH.rich_sim()
	s.phase = 7
	s.deliv_phase = {"motor": 300, "computer": 200, "heavy_frame": 150}
	TH.run(s, 20)
	assert_true(s.won)

func test_deliveries_by_belt_count_for_goal():
	var s := Sim.new(DB.new(), 5)
	s.new_game()
	var tiles := []
	for i in range(6):
		tiles.append(Vector2i(92 + i, 100))
	s.place_belt_path(tiles, 1, 0)
	var t0 := 100 * K.N + 92
	var idx: int = s.db.item_index["plate"]
	for _i in range(200):
		s._cpx = Sim.NO_PREV
		s._belt_accept(t0, idx, 0, 0.0)
		s.step(K.DT)
	assert_gt(int(s.deliv_phase.get("plate", 0)), 5)

func test_save_load_roundtrip():
	var s := Sim.new(DB.new(), 321)
	s.new_game()
	s.place("constructor", 60, 60)
	var tiles := []
	for i in range(6):
		tiles.append(Vector2i(92 + i, 100))
	s.place_belt_path(tiles, 1, 0)
	var t0 := 100 * K.N + 92
	var idx: int = s.db.item_index["plate"]
	for _i in range(15):
		s._cpx = Sim.NO_PREV
		s._belt_accept(t0, idx, 0, 0.0)
		s.step(K.DT)
	var json := JSON.stringify(s.to_dict())
	var d = JSON.parse_string(json)
	var s2 := Sim.from_dict(d, s.db)
	assert_eq(s2.phase, s.phase)
	assert_eq(s2.stock, s.stock)
	assert_eq(s2.blds.size(), s.blds.size())
	assert_eq(s2.belt_tiles.size(), s.belt_tiles.size())
	var c1 := 0
	var c2 := 0
	for t in s.belt_tiles:
		c1 += int(s.b_cnt[t])
		c2 += int(s2.b_cnt[t])
	assert_eq(c1, c2)
	TH.run(s2, 100)
	assert_gt(s2.tick_count, s.tick_count)

func test_copy_paste_and_rotation():
	var s := TH.rich_sim()
	var a := TH.free_area(s, 8, 3)
	assert_true(a.x >= 0, "hay una zona libre")
	assert_true(s.place("smelter", a.x, a.y)["ok"])
	assert_true(s.place_belt_path([Vector2i(a.x + 2, a.y), Vector2i(a.x + 3, a.y), Vector2i(a.x + 4, a.y)], 1, 0)["ok"])
	var bp := s.copy_region(a.x, a.y, a.x + 4, a.y + 1)
	assert_eq(bp["bld"].size(), 1)
	assert_eq(bp["belts"].size(), 3)
	var four := Sim.blueprint_rotated(bp, 4)
	assert_eq(four["w"], bp["w"])
	assert_eq(four["bld"][0]["dx"], bp["bld"][0]["dx"])
	assert_eq(four["belts"][2]["dx"], bp["belts"][2]["dx"])
	var b2 := TH.free_area(s, 8, 3, a.x + 10, a.y)
	assert_true(b2.x >= 0)
	var r := s.paste_apply(bp, b2.x, b2.y)
	assert_true(r["ok"])
	assert_not_null(s.building_at(b2.x, b2.y))
	assert_eq(s.b_kind[b2.y * K.N + b2.x + 3], 1)

func test_jam_detection():
	var s := TH.rich_sim()
	TH.fueled_burner(s, 90, 90)
	TH.miner_with_sink(s, TH.iron_node(s), false)
	TH.run(s, 400)
	assert_gt(s.jam_list(10.0).size(), 0, "un minero sin salida debe avisar de atasco")

func test_recipes_obtainable_chain_in_play():
	# fundidora -> constructor: produce placa de verdad
	var s := TH.rich_sim()
	TH.fueled_burner(s, 90, 90)
	var node := TH.iron_node(s)
	var m := TH.miner_with_sink(s, node, false)
	var sm := s.place("smelter", m.x + 2, m.y)
	assert_true(sm["ok"], str(sm["msg"]))
	var co := s.place("constructor", m.x + 4, m.y)
	assert_true(co["ok"], str(co["msg"]))
	var st := s.place("storage", m.x + 6, m.y)
	assert_true(st["ok"], str(st["msg"]))
	TH.run(s, 1800)
	assert_gt(TH.storage_count(s, "plate"), 10)

## Un "jugador automático" completa la línea mínima de la fase 0: minero -> fundidora -> constructor -> cinta -> Base.
func test_bot_delivers_plate_to_base_by_belt():
	var s0 := Sim.new(DB.new(), 12345)
	s0.new_game()
	var done := false
	for ni in range(s0.nodes.size()):
		var node: Dictionary = s0.nodes[ni]
		if node["res"] != "iron_ore" or node["miner"] != -1:
			continue
		var sim := Sim.new(DB.new(), 12345)
		sim.new_game()
		sim.phase = 7
		for id in sim.db.item_ids:
			sim.stock[id] = 9999
		var bu := {"ok": false}
		for off in [Vector2i(-2, -2), Vector2i(-2, 3), Vector2i(0, 3), Vector2i(0, -2), Vector2i(2, -2)]:
			bu = sim.place("burner", int(node["x"]) + off.x, int(node["y"]) + off.y)
			if bu["ok"]:
				break
		if not bu["ok"]:
			continue
		var burner: Bld = sim.blds[bu["id"]]
		burner.in_buf["wood"] = 40
		var m := sim.place("miner_mk1", int(node["x"]), int(node["y"]))
		if not m["ok"]:
			continue
		var mb: Bld = sim.blds[m["id"]]
		var sm := sim.place("smelter", mb.x + 2, mb.y)
		if not sm["ok"]:
			continue
		var co := sim.place("constructor", mb.x + 4, mb.y)
		if not co["ok"]:
			continue
		var cb: Bld = sim.blds[co["id"]]
		var base: Bld = sim.blds[sim.base_id]
		var start := Vector2i(cb.x + 2, cb.y)
		var goal := Vector2i(base.x - 1, base.y + 1)
		var path := TH.find_path(sim, start, goal)
		if path.is_empty():
			continue
		# sin arrastrar hasta dentro de la Base: el último tramo se gira solo hacia ella
		var r := sim.place_belt_path(path, 1, 0)
		if not r["ok"]:
			continue
		sim.phase = 0
		TH.run(sim, 3000)
		assert_gt(int(sim.delivered_total.get("plate", 0)), 5, "la línea completa entrega placas a la Base")
		done = true
		break
	if not done:
		pending("ningún yacimiento de hierro permite esta disposición con la semilla de prueba")


func test_belt_end_turns_toward_adjacent_building():
	var sim := Sim.new(DB.new(), 777)
	sim.new_game()
	for id in sim.db.item_ids:
		sim.stock[id] = 9999
	var base: Bld = sim.blds[sim.base_id]
	# cinta que pasa por encima de la Base, en paralelo, y acaba junto a su esquina
	var y := base.y - 1
	var tiles := []
	for x in range(base.x - 4, base.x + 1):
		tiles.append(Vector2i(x, y))
	var r := sim.place_belt_path(tiles, 1, 0)
	assert_true(r["ok"], "se traza la cinta")
	var last: int = y * K.N + base.x
	assert_eq(int(sim.b_dir[last]), 1, "el último tramo mira hacia la Base (abajo)")
	var mid: int = y * K.N + base.x - 2
	assert_eq(int(sim.b_dir[mid]), 0, "los demás tramos siguen el trazo")

func _at_smelter_objective(s: Sim) -> void:
	s.phase = 0
	var l := s.db.objectives_of(0)
	for i in range(l.size()):
		if str(l[i]["id"]) == "p0_smelter":
			s.obj_idx = i
	s._set_obj_baseline()

func test_build_objective_needs_working_machine():
	var s := TH.rich_sim()
	_at_smelter_objective(s)
	var idx := s.obj_idx
	var node := TH.iron_node(s)
	# Fundidora suelta, lejos del minero: no debe contar
	assert_true(s.place("smelter", int(node["x"]) + 12, int(node["y"]) + 12)["ok"])
	TH.run(s, 300)
	assert_eq(s.obj_idx, idx, "una Fundidora sin material no cumple el objetivo")
	assert_string_contains(s.objective_problem(), "no funciona")
	# Cadena bien hecha: minero -> fundidora -> almacén
	TH.fueled_burner(s, 90, 90)
	var m := TH.miner_with_sink(s, node, false)
	assert_true(s.place("smelter", m.x + 2, m.y)["ok"])
	s.place("storage", m.x + 4, m.y)
	TH.run(s, 600)
	assert_gt(s.obj_idx, idx, "con la cadena bien hecha se cumple")

func test_deliver_objective_explains_missing_maker():
	var s := TH.rich_sim()
	s.phase = 0
	var l := s.db.objectives_of(0)
	for i in range(l.size()):
		if str(l[i]["id"]) == "p0_deliver":
			s.obj_idx = i
	s._set_obj_baseline()
	TH.run(s, 300)
	assert_string_contains(s.objective_problem(), "Ninguna máquina fabrica")

func test_machine_without_recipe_is_reported():
	var s := TH.rich_sim()
	var node := TH.iron_node(s)
	var r := s.place("constructor", int(node["x"]) + 12, int(node["y"]) + 12)
	assert_true(r["ok"])
	TH.run(s, 1)
	var c: Bld = s.blds[r["id"]]
	c.recipe = ""   # al colocarla recibe una receta por defecto: se la quitamos
	TH.run(s, 250)
	var found := false
	var info := ""
	for b in s.bld_list:
		if b.type == "constructor":
			info += "estado=%d atasco=%.0f receta='%s' " % [b.status, b.stuck, b.recipe]
	for a in s.jam_list(20.0):
		if str(a["type"]) == "constructor" and int(a["status"]) == K.ST_NO_RECIPE:
			found = true
	assert_true(found, "una máquina sin receta aparece en Atascos: " + info)
