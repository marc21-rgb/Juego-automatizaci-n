# Informe de equilibrio

Generado por `tools/balance.py` a partir de `data/`. No editar a mano.

**Resultado:** correcto · 0 errores · 1 avisos · duración total estimada **9 h 25 min** (objetivo 6-20 h).

## Avisos
- Las fases no son cada vez más largas: fase 5 (33 min) < fase 4 (1 h 17 min)

## Línea mínima de la fase 0 (cabe en el inventario inicial)

41 placa (de 50), 22 varilla (de 50)

## Duración estimada por fase

| Fase | Entrega | Máquinas al inicio → final | Producción | Total (con margen) |
|---|---|---|---|---|
| 0 | 50 placa, 50 varilla | 1 → 6 | 16 min | **31 min** |
| 1 | 100 placa, 200 tornillo, 100 cable, 100 hormigón | 6 → 13 | 19 min | **34 min** |
| 2 | 50 placa reforzada, 40 rotor | 13 → 25 | 38 min | **53 min** |
| 3 | 200 viga, 200 tubo, 50 marco modular | 25 → 37 | 36 min | **51 min** |
| 4 | 100 motor, 100 marco modular | 37 → 58 | 1 h 02 min | **1 h 17 min** |
| 5 | 200 circuito, 300 goma, 300 plástico | 58 → 64 | 18 min | **33 min** |
| 6 | 100 ordenador, 50 marco pesado | 64 → 90 | 1 h 17 min | **1 h 32 min** |
| 7 | 300 motor, 200 ordenador, 150 marco pesado | 90 → 100 | 2 h 58 min | **3 h 13 min** |

Total: **9 h 25 min**.

## Mapa: capacidad de los nodos (caso peor garantizado) frente a la demanda máxima

| Recurso | Nodos | Capacidad/min | Demanda máx./min | Fase | Margen |
|---|---|---|---|---|---|
| Mineral de hierro | 16 | 315 | 185 | 7 | x1.7 |
| Mineral de cobre | 10 | 225 | 46 | 7 | x4.9 |
| Piedra | 10 | 225 | 47 | 7 | x4.8 |
| Madera | 14 | 105 | 4 | 2 | x28.3 |
| Carbón | 16 | 315 | 191 | 7 | x1.7 |
| Petróleo | 8 | 195 | 54 | 5 | x3.6 |

## Materias primas totales por fase (entrega + edificios construidos)

| Fase | Mineral de hierro | Mineral de cobre | Piedra | Madera | Carbón | Petróleo |
|---|---|---|---|---|---|---|
| 0 | 236 | 0 | 0 | 12 | 0 | 0 |
| 1 | 336 | 100 | 300 | 51 | 0 | 0 |
| 2 | 1849 | 21 | 31 | 197 | 0 | 0 |
| 3 | 3438 | 53 | 85 | 0 | 1955 | 0 |
| 4 | 7702 | 921 | 122 | 0 | 3983 | 0 |
| 5 | 899 | 1349 | 101 | 0 | 2042 | 1800 |
| 6 | 11590 | 3577 | 3206 | 0 | 11476 | 2931 |
| 7 | 35806 | 8913 | 9072 | 0 | 36839 | 5773 |

## Supuestos del modelo

- Eficiencia media de la fábrica: 50%; el jugador construye 20 máquinas/hora (con 8 casillas de cinta cada una); 15 min fijos por fase (tutorial, exploración, objetivos).
- Pureza media de los nodos: x1.05. Solo se cuenta la entrega y la construcción de la fábrica; las mejoras de fin de fase no se modelan.
- Es una estimación por cálculo, no una simulación: se recalibra con las partidas reales.
