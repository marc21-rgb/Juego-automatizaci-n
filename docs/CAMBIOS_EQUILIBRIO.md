# Cambios de equilibrio respecto a la especificación

Resultado del paso 1 (`python3 tools/balance.py --informe docs/EQUILIBRIO.md`). El informe completo y actual está en `docs/EQUILIBRIO.md`.

## Lo que se mantiene tal cual
Todas las recetas, costes de edificios, potencias y tasas del documento. Con ellas, todo coste y toda receta se puede obtener con lo desbloqueado en su fase y ninguna fase bloquea (desde cero, con recolección y fabricación manual, se puede construir todo).

## Lo que se cambia y por qué

### Entregas a la Base
Con las cifras originales la duración estimada era **9 h 10 min** (objetivo 10–20 h) y la fase 5 salía más corta que la 4.

| Fase | Original | Nuevo |
|---|---|---|
| 3 | 200 viga, 200 tubo, 50 marco modular | 250 viga, 250 tubo, 60 marco modular |
| 4 | 100 motor, 100 marco modular | 120 motor, 120 marco modular |
| 5 | 200 circuito, 300 goma, 300 plástico | 1000 circuito, 1500 goma, 1500 plástico |
| 6 | 100 ordenador, 50 marco pesado | 200 ordenador, 100 marco pesado |
| 7 | 300 motor, 200 ordenador, 150 marco pesado | 400 motor, 300 ordenador, 200 marco pesado |

Las fases 0, 1 y 2 no cambian. Resultado: **12 h 01 min** y cada fase más larga que la anterior.

### Mapa (nodos por recurso)
Hierro 12 → 16 y carbón 10 → 16: con las cantidades originales de la fase 7, el hierro y el carbón quedaban con margen x1.1 sobre la demanda. Ahora el margen mínimo es x1.5.

### Tope de edificios en el modelo
Mi primer modelo suponía que el jugador sigue construyendo sin límite y estimaba ~750 edificios al final, por encima del objetivo de rendimiento (500). Ahora el modelo se detiene en 500 edificios (unas 100 máquinas con sus cintas) y la fase 7 se alarga en vez de crecer. **Implicación de diseño:** a partir de la fase 6 el jugador tiene que mejorar (cintas Mk3, mineros Mk2, mejoras de fin de fase) en vez de construir más.

### Comprobación de niveles
El documento hace tornillo desde varilla, cable desde alambre y marco modular desde placa reforzada (mismo nivel). Se permite el mismo nivel, nunca uno superior, y se vigilan los ciclos. No se tocaron las recetas.

## Decisiones tomadas (ambigüedades)
- La Base solo acepta entregas por cinta. Si no, las 50 placas y 50 varillas iniciales completarían la fase 0 sin jugar.
- Recolección manual: 10 unidades/min de hierro, cobre, piedra, madera y carbón. Fabricación manual a 10 % de la velocidad, solo con recetas de Fundidora y Constructor. Es lo que impide los bloqueos.
- Línea mínima de la fase 0: 1 leñador, 1 quemador, 1 minero, 1 fundidora, 1 constructor y 16 casillas de cinta = 41 placas y 22 varillas, dentro de las 50+50 iniciales.

## Límites de la estimación de duración
Es un cálculo con supuestos del jugador (50 % de eficiencia, 20 máquinas/hora, 15 min fijos por fase), no una simulación ni una partida real. Se recalibrará con tus partidas. Las mejoras de fin de fase no se modelan.
