extends GutTest

func _line_to_base(s: Sim, kind: int, n: int = 8) -> int:
	# cinta recta hacia el este hasta la Base (ocupa x 98..101, y 98..101)
	var tiles := []
	for i in range(n):
		tiles.append(Vector2i(98 - n + i, 100))
	var r := s.place_belt_path(tiles, kind, 0)
	assert_true(r["ok"], str(r["msg"]))
	return int(tiles[0].x) + int(tiles[0].y) * K.N

## Fuente ideal: emite un objeto cada 1/caudal segundos, con la posición fraccionaria exacta dentro del tick
## (como hace una cinta que alimenta a otra). Se mide tras calentar el tramo, para no contar la latencia.
func _feed_and_count(kind: int, seconds: int) -> int:
	var s := TH.rich_sim()
	var t0 := _line_to_base(s, kind)
	var idx: int = s.db.item_index["plate"]
	var speed: float = float(K.BELT_SPEED[kind])
	var per_s: float = speed / K.SPACING
	var warm := 30
	var due := 0.0
	var counted_from := 0
	for i in range(warm * 10 + seconds * 10):
		var now := float(i + 1) * K.DT
		if i == warm * 10:
			counted_from = int(s.delivered_total.get("plate", 0))
		while due <= now:
			s._cpx = Sim.NO_PREV
			var e := (now - due) * speed
			if not s._belt_accept(t0, idx, 0, e):
				break
			due += 1.0 / per_s
		s.step(K.DT)
	return int(s.delivered_total.get("plate", 0)) - counted_from

func test_belt_mk1_throughput_60_per_min():
	var n := _feed_and_count(1, 60)
	assert_between(n, 56, 62, "Mk1 en 60 s")

func test_belt_mk2_throughput_120_per_min():
	var n := _feed_and_count(2, 60)
	assert_between(n, 112, 124, "Mk2 en 60 s")

func test_belt_mk3_throughput_270_per_min():
	var n := _feed_and_count(3, 60)
	assert_between(n, 250, 280, "Mk3 en 60 s")

func test_belt_turns_automatically():
	var s := TH.rich_sim()
	var tiles := [Vector2i(90, 90), Vector2i(91, 90), Vector2i(92, 90), Vector2i(92, 91), Vector2i(92, 92)]
	s.place_belt_path(tiles, 1, 0)
	assert_eq(s.b_dir[90 * K.N + 91], 0)
	assert_eq(s.b_dir[90 * K.N + 92], 1)
	assert_eq(s.b_dir[91 * K.N + 92], 1)

func test_belt_blocked_when_end_is_empty():
	var s := TH.rich_sim()
	s.place_belt_path([Vector2i(10, 10), Vector2i(11, 10), Vector2i(12, 10)], 1, 0)
	var t0 := 10 * K.N + 10
	var idx: int = s.db.item_index["plate"]
	var accepted := 0
	for _i in range(100):
		s._cpx = Sim.NO_PREV
		if s._belt_accept(t0, idx, 0, 0.0):
			accepted += 1
		s.step(K.DT)
	assert_between(accepted, 2, 5, "una cinta de 3 casillas (un objeto por casilla) no admite infinitos objetos")

func test_splitter_distributes():
	var s := TH.rich_sim()
	# entrada por el oeste en (50,50), divisor en (51,50), salidas al este, norte y sur con cintas cortas
	s.place_belt_path([Vector2i(48, 50), Vector2i(49, 50), Vector2i(50, 50)], 1, 0)
	s.place("splitter", 51, 50, 0)
	s.place_belt_path([Vector2i(52, 50), Vector2i(53, 50)], 1, 0)
	s.place_belt_path([Vector2i(51, 49), Vector2i(51, 48)], 1, 3)
	s.place_belt_path([Vector2i(51, 51), Vector2i(51, 52)], 1, 1)
	var idx: int = s.db.item_index["plate"]
	var t0 := 50 * K.N + 48
	for _i in range(900):
		s._cpx = Sim.NO_PREV
		s._belt_accept(t0, idx, 0, 0.0)
		s.step(K.DT)
	var a := int(s.b_cnt[50 * K.N + 53]) + int(s.b_cnt[50 * K.N + 52])
	var b := int(s.b_cnt[48 * K.N + 51]) + int(s.b_cnt[49 * K.N + 51])
	var c := int(s.b_cnt[52 * K.N + 51]) + int(s.b_cnt[51 * K.N + 51])
	assert_gt(a, 0, "sale por el este")
	assert_gt(b, 0, "sale por el norte")
	assert_gt(c, 0, "sale por el sur")

func test_cost_of_belts_is_one_plate_per_two_tiles():
	var s := Sim.new(DB.new(), 5)
	s.new_game()
	var start_plates := int(s.stock["plate"])
	var tiles := []
	for i in range(10):
		tiles.append(Vector2i(20 + i, 20))
	s.place_belt_path(tiles, 1, 0)
	assert_eq(start_plates - int(s.stock["plate"]), 5)
	s.undo()
	assert_eq(int(s.stock["plate"]), start_plates)
