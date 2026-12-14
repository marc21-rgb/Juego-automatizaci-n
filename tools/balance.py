#!/usr/bin/env python3
"""Comprobación de equilibrio. Lee data/*.json (solo biblioteca estándar).

Comprueba:
  1. Todo coste y toda receta se puede obtener con lo desbloqueado hasta ese momento.
  2. Ninguna fase provoca un bloqueo (arranque desde cero con fabricación manual).
  3. Los nodos del mapa bastan para terminar.
  4. Duración estimada de cada fase (objetivo total 10-20 h, fases cada vez más largas).

Uso: python3 tools/balance.py [--informe docs/EQUILIBRIO.md]
Código de salida: 0 si no hay errores; 1 si alguna comprobación falla.
"""
import json
import math
import sys
from pathlib import Path

import os
DATA = Path(os.environ.get("BALANCE_DATA") or Path(__file__).resolve().parent.parent / "data")
ERRORS: list[str] = []
WARNINGS: list[str] = []


def load(name):
    with open(DATA / f"{name}.json", encoding="utf-8") as f:
        return json.load(f)


items = {i["id"]: i for i in load("items")["items"]}
buildings = {b["id"]: b for b in load("buildings")["buildings"]}
recipes = load("recipes")["recipes"]
milestones = sorted(load("milestones")["milestones"], key=lambda m: m["phase"])
mapd = load("map")
start = load("start")
model = load("balance_model")
PHASES = [m["phase"] for m in milestones]
LAST = max(PHASES)
recipe_of: dict[str, dict] = {}


def err(msg):
    ERRORS.append(msg)


def warn(msg):
    WARNINGS.append(msg)


# ---------------------------------------------------------------- 0. integridad
def check_integrity():
    seen = set()
    for i in items.values():
        k = (i["color"], i["shape"])
        if k in seen:
            err(f"Objeto {i['id']}: color+forma repetidos {k}")
        seen.add(k)
    for r in recipes:
        m = buildings.get(r["machine"])
        if not m:
            err(f"Receta {r['id']}: máquina desconocida {r['machine']}")
            continue
        if r["phase"] < m["phase"]:
            err(f"Receta {r['id']} (fase {r['phase']}) usa {m['id']} que llega en la fase {m['phase']}")
        if len(r["inputs"]) > m.get("inputs", 1):
            err(f"Receta {r['id']}: {len(r['inputs'])} entradas pero {m['id']} admite {m.get('inputs', 1)}")
        for out in r["outputs"]:
            if out in recipe_of:
                err(f"Objeto {out} lo producen dos recetas")
            recipe_of[out] = r
            if out not in items:
                err(f"Receta {r['id']}: salida desconocida {out}")
            for inp in r["inputs"]:
                if inp not in items:
                    err(f"Receta {r['id']}: entrada desconocida {inp}")
                elif items[inp]["level"] > items[out]["level"]:
                    err(f"Receta {r['id']}: {inp} (nivel {items[inp]['level']}) es de nivel superior a {out}")
    for b in buildings.values():
        for it in b["cost"]:
            if it not in items:
                err(f"Edificio {b['id']}: coste desconocido {it}")
    for m in milestones:
        for it in m["delivery"]:
            if it not in items:
                err(f"Hito {m['phase']}: objeto desconocido {it}")


def best_belt(p):
    belts = [b["rate"] for b in buildings.values() if b["kind"] == "belt" and b["phase"] <= p]
    return max(belts)


def check_belts():
    """Ningún flujo de entrada o salida supera la cinta disponible en esa fase."""
    for r in recipes:
        cap = best_belt(r["phase"])
        for side in ("inputs", "outputs"):
            for it, q in r[side].items():
                if q > cap:
                    err(f"Receta {r['id']}: {it} {q}/min supera la cinta de la fase {r['phase']} ({cap}/min)")


# ---------------------------------------------------------------- 1. obtenibilidad
def extractors(item, p):
    return [b for b in buildings.values()
            if b["kind"] == "extractor" and b["phase"] <= p and item in b.get("extracts", [])]


def producible(item, p, memo=None, stack=()):
    memo = {} if memo is None else memo
    key = (item, p)
    if key in memo:
        return memo[key]
    if item in stack:
        return False
    if items[item].get("raw"):
        ok = bool(extractors(item, p))
    else:
        r = recipe_of.get(item)
        ok = bool(r and r["phase"] <= p and buildings[r["machine"]]["phase"] <= p
                  and all(producible(i, p, memo, stack + (item,)) for i in r["inputs"]))
    memo[key] = ok
    return ok


def check_obtainable():
    for b in buildings.values():
        for it in b["cost"]:
            if not producible(it, b["phase"]):
                err(f"Coste de {b['id']} ({it}) no se puede obtener en la fase {b['phase']}")
    for m in milestones:
        for it in m["delivery"]:
            if not producible(it, m["phase"]):
                err(f"Entrega de la fase {m['phase']}: {it} no se puede fabricar con lo desbloqueado")
    for r in recipes:
        for it in r["inputs"]:
            if not producible(it, r["phase"]):
                err(f"Receta {r['id']}: entrada {it} no obtenible en la fase {r['phase']}")
    # energía
    for p in PHASES:
        gens = [b for b in buildings.values() if b["kind"] == "generator" and b["phase"] <= p]
        if not gens:
            err(f"Fase {p}: no hay generadores")
        for g in gens:
            for f in g["fuel"]:
                if not producible(f, g["phase"]):
                    err(f"Combustible {f} de {g['id']} no obtenible")


# ---------------------------------------------------------------- 2. bloqueos
def check_lockouts():
    man = start["manual"]
    # a) arranque desde cero con solo recolección y fabricación manual
    for p in PHASES:
        built: set[str] = set()
        avail_buildings = {b["id"] for b in buildings.values() if b["phase"] <= p}

        def available(item, built=built, p=p, stack=()):
            if item in stack:
                return False
            if items[item].get("raw"):
                if item in man["gatherable"]:
                    return True
                return any(e["id"] in built for e in extractors(item, p))
            r = recipe_of.get(item)
            if not r or r["phase"] > p:
                return False
            machine_ok = r["machine"] in man["craft_machines"] or r["machine"] in built
            return machine_ok and all(available(i, built, p, stack + (item,)) for i in r["inputs"])

        changed = True
        while changed:
            changed = False
            for bid in sorted(avail_buildings - built):
                if all(available(it) for it in buildings[bid]["cost"]):
                    built.add(bid)
                    changed = True
        missing = avail_buildings - built
        if missing:
            err(f"Bloqueo en la fase {p}: desde cero no se pueden construir {sorted(missing)}")
    # b) la línea mínima de la fase 0 cabe en el inventario inicial
    line = start["minimal_phase0_line"]
    need: dict[str, float] = {}
    for bid, n in line["buildings"].items():
        for it, q in buildings[bid]["cost"].items():
            need[it] = need.get(it, 0) + q * n
    belt = buildings["belt_mk1"]
    for it, q in belt["cost"].items():
        need[it] = need.get(it, 0) + q * math.ceil(line["belt_tiles"] / belt["tiles"])
    for it, q in need.items():
        have = start["inventory"].get(it, 0)
        if q > have:
            err(f"Línea mínima de la fase 0: necesita {q} {it} y se empieza con {have}")
    return need


# ---------------------------------------------------------------- modelo de producción
def purity_mean():
    return sum(v["mult"] * v["weight"] for v in mapd["purity"].values())


PM = purity_mean()


def ext_rate(item, p):
    ex = extractors(item, p)
    best = max(ex, key=lambda b: b["rate"])
    return best["rate"] * (1 if item == "wood" else PM), best["id"]


def need_mm(item, qty, p, mm=None, raw=None):
    """Minutos-máquina por edificio y materias primas para producir qty de item."""
    mm = {} if mm is None else mm
    raw = {} if raw is None else raw
    if items[item].get("raw"):
        rate, bid = ext_rate(item, p)
        mm[bid] = mm.get(bid, 0) + qty / rate
        raw[item] = raw.get(item, 0) + qty
        return mm, raw
    r = recipe_of[item]
    runs = qty / r["outputs"][item]
    mm[r["machine"]] = mm.get(r["machine"], 0) + runs
    for i, q in r["inputs"].items():
        need_mm(i, runs * q, p, mm, raw)
    return mm, raw


def add(a, b, k=1.0):
    for key, v in b.items():
        a[key] = a.get(key, 0) + v * k


def phase_demand(p):
    """Demanda de la entrega de la fase p (con generación eléctrica incluida)."""
    mm, raw = {}, {}
    for it, q in milestones[p]["delivery"].items():
        need_mm(it, q, p, mm, raw)
    # energía: minutos-máquina x MW -> minutos de generador y su combustible
    gens = [b for b in buildings.values() if b["kind"] == "generator" and b["phase"] <= p]
    g = max(gens, key=lambda b: b["power_gen"])
    for _ in range(2):  # el combustible también consume energía (2.ª iteración)
        energy = sum(m * buildings[b].get("power_use", 0) for b, m in mm.items())
        gmin = energy / g["power_gen"]
        mm[g["id"]] = gmin
        for f, q in g["fuel"].items():
            need_mm(f, gmin * q, p, mm, raw)
    return mm, raw


def building_cost_mm(bid, p):
    mm, raw = {}, {}
    for it, q in buildings[bid]["cost"].items():
        need_mm(it, q, p, mm, raw)
    return sum(mm.values()), raw


def estimate_phase(p, n0):
    mm, raw = phase_demand(p)
    total_mm = sum(mm.values())
    # coste medio de construir una máquina (ponderado por uso) + cintas
    wavg, rawavg = 0.0, {}
    wsum = sum(mm.values())
    for bid, m in mm.items():
        c, rw = building_cost_mm(bid, p)
        wavg += c * m / wsum
        add(rawavg, rw, m / wsum)
    belt = max((b for b in buildings.values() if b["kind"] == "belt" and b["phase"] <= p), key=lambda b: b["rate"])
    belt_c, belt_raw = building_cost_mm(belt["id"], p)
    per_machine = wavg + belt_c * model["belt_tiles_per_machine"] / belt["tiles"]
    add(rawavg, belt_raw, model["belt_tiles_per_machine"] / belt["tiles"])
    eta, g = model["efficiency"], model["build_machines_per_hour"] / 60.0
    cap = model["max_buildings_target"] / (1 + model["belt_tiles_per_machine"] / 2)  # máquinas máx.

    def built_by(T):
        return max(0.0, min(g * T, cap - n0))

    def avail(T):  # minutos-máquina útiles acumulados en T minutos
        tc = max(0.0, (cap - n0) / g) if g else 0.0
        if T <= tc:
            return eta * (n0 * T + g * T * T / 2)
        return eta * (n0 * tc + g * tc * tc / 2 + max(n0 + g * tc, n0) * (T - tc))

    lo_t, hi_t = 1.0, 1e6
    for _ in range(200):  # bisección: avail(T) = demanda + coste de lo construido
        T = (lo_t + hi_t) / 2
        if avail(T) >= total_mm + built_by(T) * per_machine:
            hi_t = T
        else:
            lo_t = T
    T = max(hi_t, 1.0)
    built = built_by(T)
    raw_total = dict(raw)
    add(raw_total, rawavg, built)
    return {
        "phase": p, "mm": mm, "mm_total": total_mm, "raw_delivery": raw,
        "T_prod": T, "T": T + model["overhead_min_per_phase"],
        "n0": n0, "n_end": n0 + built, "built": built,
        "per_machine_mm": per_machine, "raw_total": raw_total,
    }


# ---------------------------------------------------------------- 3. mapa
def node_capacity(res, p, worst=True):
    n = next(x for x in mapd["nodes"] if x["resource"] == res)
    rate, _ = ext_rate(res, p)
    rate /= PM if res != "wood" else 1  # tasa base sin pureza media
    if res == "wood":
        return n["count"] * rate * 0.5
    pu = mapd["purity"]
    if worst:
        g = n.get("guaranteed", {})
        hi, no = g.get("high", 0), g.get("normal", 0)
        rest = max(n["count"] - hi - no, 0)
        mult = hi * pu["high"]["mult"] + no * pu["normal"]["mult"] + rest * pu["low"]["mult"]
    else:
        mult = n["count"] * PM
    return mult * rate * 0.5  # solo la mitad de los nodos son alcanzables/útiles a la vez


def check_map(results):
    rows = []
    for res in [i for i in items.values() if i.get("raw")]:
        rid = res["id"]
        n = next((x for x in mapd["nodes"] if x["resource"] == rid), None)
        if not n:
            err(f"No hay nodos de {rid} en el mapa")
            continue
        peak, peak_p = 0.0, 0
        for r in results:
            rate = r["raw_total"].get(rid, 0) / r["T"]
            if rate > peak:
                peak, peak_p = rate, r["phase"]
        cap = node_capacity(rid, LAST)
        ratio = cap / peak if peak else float("inf")
        rows.append((rid, n["count"], cap, peak, peak_p, ratio))
        if peak and ratio < 1.0:
            err(f"Mapa: {rid} insuficiente (capacidad {cap:.0f}/min < demanda {peak:.0f}/min en la fase {peak_p})")
        elif peak and ratio < 1.5:
            warn(f"Mapa: {rid} justo (capacidad {cap:.0f}/min, demanda {peak:.0f}/min en la fase {peak_p})")
    area = mapd["size"] // 2
    for n in mapd["nodes"]:
        if n["max_dist"] > area:
            err(f"Nodos de {n['resource']}: distancia máxima {n['max_dist']} fuera del mapa")
    return rows


# ---------------------------------------------------------------- informe
def fmt_t(minutes):
    h, m = divmod(round(minutes), 60)
    return f"{h} h {m:02d} min" if h else f"{m} min"


def main():
    informe = None
    if "--informe" in sys.argv:
        informe = Path(sys.argv[sys.argv.index("--informe") + 1])
    check_integrity()
    check_belts()
    check_obtainable()
    need0 = check_lockouts()
    results, n0 = [], model["initial_machines"]
    for p in PHASES:
        r = estimate_phase(p, n0)
        results.append(r)
        n0 = r["n_end"]
    rows = check_map(results)
    total = sum(r["T"] for r in results)
    lo, hi = model["target_total_hours"]
    if not lo * 60 <= total <= hi * 60:
        err(f"Duración total {total / 60:.1f} h fuera del objetivo {lo}-{hi} h")
    for a, b in zip(results[1:], results[2:]):
        if b["T"] < a["T"] * 0.95:
            warn(f"Las fases no son cada vez más largas: fase {b['phase']} ({fmt_t(b['T'])}) < fase {a['phase']} ({fmt_t(a['T'])})")
    peak_buildings = max(r["n_end"] * (1 + model["belt_tiles_per_machine"] / 2) for r in results)
    if peak_buildings > model["max_buildings_target"] * 1.5:
        warn(f"Edificios estimados al final: {peak_buildings:.0f} (objetivo de rendimiento {model['max_buildings_target']})")

    L = []
    L.append("# Informe de equilibrio\n")
    L.append("Generado por `tools/balance.py` a partir de `data/`. No editar a mano.\n")
    L.append(f"**Resultado:** {'FALLA' if ERRORS else 'correcto'} · {len(ERRORS)} errores · {len(WARNINGS)} avisos · "
             f"duración total estimada **{fmt_t(total)}** (objetivo {lo}-{hi} h).\n")
    if ERRORS:
        L.append("## Errores\n" + "\n".join(f"- {e}" for e in ERRORS) + "\n")
    if WARNINGS:
        L.append("## Avisos\n" + "\n".join(f"- {w}" for w in WARNINGS) + "\n")
    L.append("## Línea mínima de la fase 0 (cabe en el inventario inicial)\n")
    L.append(", ".join(f"{q:g} {items[i]['name'].lower()} (de {start['inventory'].get(i, 0)})" for i, q in need0.items()) + "\n")
    L.append("## Duración estimada por fase\n")
    L.append("| Fase | Entrega | Máquinas al inicio → final | Producción | Total (con margen) |\n|---|---|---|---|---|")
    for r, m in zip(results, milestones):
        entrega = ", ".join(f"{q} {items[i]['name'].lower()}" for i, q in m["delivery"].items())
        L.append(f"| {r['phase']} | {entrega} | {r['n0']:.0f} → {r['n_end']:.0f} | {fmt_t(r['T_prod'])} | **{fmt_t(r['T'])}** |")
    L.append(f"\nTotal: **{fmt_t(total)}**.\n")
    L.append("## Mapa: capacidad de los nodos (caso peor garantizado) frente a la demanda máxima\n")
    L.append("| Recurso | Nodos | Capacidad/min | Demanda máx./min | Fase | Margen |\n|---|---|---|---|---|---|")
    for rid, cnt, cap, peak, pp, ratio in rows:
        L.append(f"| {items[rid]['name']} | {cnt} | {cap:.0f} | {peak:.0f} | {pp} | x{ratio:.1f} |")
    L.append("\n## Materias primas totales por fase (entrega + edificios construidos)\n")
    L.append("| Fase | " + " | ".join(items[i["id"]]["name"] for i in items.values() if i.get("raw")) + " |")
    L.append("|---|" + "---|" * sum(1 for i in items.values() if i.get("raw")))
    for r in results:
        L.append(f"| {r['phase']} | " + " | ".join(f"{r['raw_total'].get(i['id'], 0):.0f}" for i in items.values() if i.get("raw")) + " |")
    L.append("\n## Supuestos del modelo\n")
    L.append(f"- Eficiencia media de la fábrica: {model['efficiency']:.0%}; el jugador construye {model['build_machines_per_hour']} máquinas/hora "
             f"(con {model['belt_tiles_per_machine']} casillas de cinta cada una); {model['overhead_min_per_phase']} min fijos por fase (tutorial, exploración, objetivos).")
    L.append(f"- Pureza media de los nodos: x{PM:.2f}. Solo se cuenta la entrega y la construcción de la fábrica; las mejoras de fin de fase no se modelan.")
    L.append("- Es una estimación por cálculo, no una simulación: se recalibra con las partidas reales.")
    text = "\n".join(L) + "\n"
    if informe:
        informe.parent.mkdir(parents=True, exist_ok=True)
        informe.write_text(text, encoding="utf-8")
    print(text)
    return 1 if ERRORS else 0


if __name__ == "__main__":
    sys.exit(main())
