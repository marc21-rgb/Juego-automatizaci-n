# Informe de equilibrio

Generado por `tools/balance.py` a partir de `data/`. No editar a mano.

**Resultado:** correcto · 0 errores · 0 avisos · duración total estimada **12 h 01 min** (objetivo 10-20 h).

## Línea mínima de la fase 0 (cabe en el inventario inicial)

41 placa (de 50), 22 varilla (de 50)

## Duración estimada por fase

| Fase | Entrega | Máquinas al inicio → final | Producción | Total (con margen) |
|---|---|---|---|---|
| 0 | 50 placa, 50 varilla | 1 → 6 | 16 min | **31 min** |
| 1 | 100 placa, 200 tornillo, 100 cable, 100 hormigón | 6 → 13 | 19 min | **34 min** |
| 2 | 50 placa reforzada, 40 rotor | 13 → 25 | 38 min | **53 min** |
| 3 | 250 viga, 250 tubo, 60 marco modular | 25 → 39 | 42 min | **57 min** |
| 4 | 120 motor, 120 marco modular | 39 → 62 | 1 h 09 min | **1 h 24 min** |
| 5 | 1000 circuito, 1500 goma, 1500 plástico | 62 → 86 | 1 h 11 min | **1 h 26 min** |
| 6 | 200 ordenador, 100 marco pesado | 86 → 100 | 1 h 48 min | **2 h 03 min** |
| 7 | 400 motor, 300 ordenador, 200 marco pesado | 100 → 100 | 3 h 59 min | **4 h 14 min** |

Total: **12 h 01 min**.

## Mapa: capacidad de los nodos (caso peor garantizado) frente a la demanda máxima

| Recurso | Nodos | Capacidad/min | Demanda máx./min | Fase | Margen |
|---|---|---|---|---|---|
| Mineral de hierro | 16 | 315 | 184 | 7 | x1.7 |
| Mineral de cobre | 10 | 225 | 77 | 5 | x2.9 |
| Piedra | 10 | 225 | 50 | 6 | x4.5 |
| Madera | 14 | 105 | 4 | 2 | x28.3 |
| Carbón | 16 | 315 | 199 | 7 | x1.6 |
| Petróleo | 8 | 195 | 105 | 5 | x1.9 |

## Materias primas totales por fase (entrega + edificios construidos)

| Fase | Mineral de hierro | Mineral de cobre | Piedra | Madera | Carbón | Petróleo |
|---|---|---|---|---|---|---|
| 0 | 236 | 0 | 0 | 12 | 0 | 0 |
| 1 | 336 | 100 | 300 | 51 | 0 | 0 |
| 2 | 1849 | 21 | 31 | 197 | 0 | 0 |
| 3 | 4148 | 62 | 100 | 0 | 2418 | 0 |
| 4 | 9046 | 1094 | 135 | 0 | 4771 | 0 |
| 5 | 3464 | 6575 | 390 | 0 | 9930 | 9000 |
| 6 | 18886 | 6608 | 6114 | 0 | 22076 | 5788 |
| 7 | 46600 | 12800 | 12000 | 0 | 50353 | 8640 |

## Supuestos del modelo

- Eficiencia media de la fábrica: 50%; el jugador construye 20 máquinas/hora (con 8 casillas de cinta cada una); 15 min fijos por fase (tutorial, exploración, objetivos).
- Pureza media de los nodos: x1.05. Solo se cuenta la entrega y la construcción de la fábrica; las mejoras de fin de fase no se modelan.
- Es una estimación por cálculo, no una simulación: se recalibra con las partidas reales.
