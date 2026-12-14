extends GutTest

func test_miner_rate_matches_purity():
	var s := TH.rich_sim()
	TH.fueled_burner(s, 90, 90)
	var node := TH.iron_node(s)
	TH.miner_with_sink(s, node)
	TH.run(s, 600)
	var got := TH.storage_count(s, "iron_ore")
	var expected := 30.0 * float(node["mult"])
	assert_between(float(got), expected * 0.85, expected * 1.1, "mineral en 60 s")

func test_miner_without_power_does_not_work():
	var s := TH.rich_sim()
	TH.miner_with_sink(s, TH.iron_node(s))
	TH.run(s, 300)
	assert_lt(TH.storage_count(s, "iron_ore"), 3)

func test_smelter_chain_30_per_min():
	var s := TH.rich_sim()
	TH.fueled_burner(s, 90, 90)
	var node := TH.iron_node(s)
	var m := TH.miner_with_sink(s, node, false)
	var r1 := s.place("smelter", m.x + 2, m.y)
	assert_true(r1["ok"], str(r1["msg"]))
	var r2 := s.place("storage", m.x + 4, m.y)
	assert_true(r2["ok"], str(r2["msg"]))
	TH.run(s, 1200)
	var ing := TH.storage_count(s, "iron_ingot")
	var limit := 30.0 * minf(1.0, float(node["mult"]))
	assert_between(float(ing), limit * 2.0 * 0.7, limit * 2.0 * 1.05, "lingotes en 120 s")

func test_power_overload_slows_proportionally():
	var s := TH.rich_sim()
	TH.fueled_burner(s, 90, 90)
	var i := 0
	var placed := 0
	while placed < 5 and i < 16:
		var node := TH.iron_node(s, i)
		i += 1
		if node.is_empty():
			break
		var r := s.place("miner_mk1", int(node["x"]), int(node["y"]))
		if r["ok"]:
			placed += 1
			var m: Bld = s.blds[r["id"]]
			s.place("storage", m.x + 2, m.y)
	assert_eq(placed, 5)
	TH.run(s, 50)
	assert_almost_eq(s.power_demand, 25.0, 0.01)
	assert_almost_eq(s.power_ratio, 0.8, 0.02)

func test_generator_runs_out_of_fuel():
	var s := TH.rich_sim()
	var b := TH.fueled_burner(s, 90, 90)
	b.in_buf["wood"] = 1
	TH.run(s, 100)
	assert_almost_eq(s.power_supply, 20.0, 0.01)
	TH.run(s, 300)
	assert_almost_eq(s.power_supply, 0.0, 0.01)
	assert_eq(b.status, K.ST_NO_FUEL)

func test_manual_gather_10_per_minute():
	var s := Sim.new(DB.new(), 3)
	s.new_game()
	var w0 := int(s.stock.get("wood", 0))
	s.set_gather("wood")
	TH.run(s, 600)
	assert_between(int(s.stock.get("wood", 0)) - w0, 9, 11)

func test_manual_craft_is_slow_but_possible():
	var s := Sim.new(DB.new(), 3)
	s.new_game()
	s.stock["iron_ingot"] = 10
	var r := s.start_craft("rod", 1)
	assert_true(r["ok"], str(r["msg"]))
	TH.run(s, 600)
	assert_gt(int(s.stock["rod"]), 50)
