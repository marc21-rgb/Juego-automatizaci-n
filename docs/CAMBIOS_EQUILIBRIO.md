# Cambios de equilibrio respecto a la especificación

El informe completo y actual está en `docs/EQUILIBRIO.md` (se regenera con `python3 tools/balance.py --informe docs/EQUILIBRIO.md`).

## Se mantiene tal cual
Todas las recetas, costes de edificios, potencias, tasas y **las entregas a la Base de las 8 fases** del documento original. Con ellas todo coste y toda receta se puede obtener con lo desbloqueado en su fase y ninguna fase bloquea.

## Cambios y por qué
- **Entregas:** en una primera pasada se subieron para alcanzar 10-20 h; el usuario pidió no inflar y se **revirtieron**. La duración estimada con las cifras originales es de unas 9 h 25 min si se juega con eficiencia; el reto está en diseñar y optimizar, no en alargar a la fuerza. La franja objetivo del modelo es 6-20 h.
- **Objetivos cortos con premio** (`data/objectives.json`, 40 objetivos, 3-10 min cada uno) guían cada fase y dan sesiones de 5 a 15 minutos. Los premios son pequeños y van al almacén de la Base.
- **Mejoras de fin de fase** (`data/upgrades.json`, 8 mejoras, se elige 1 de 3): efectos pequeños y ninguna imprescindible.
- **Mapa:** hierro 12 → 16 yacimientos y carbón 10 → 16, para que haya margen suficiente con las entregas originales de la fase 7.
- **Tope de edificios del modelo:** el modelo se detiene en 500 edificios (objetivo de rendimiento). A partir de la fase 6 conviene mejorar (cintas Mk3, mineros Mk2, mejoras) más que ampliar.
- **Comprobación de niveles:** se permite el mismo nivel de receta, nunca uno superior (el documento hace tornillo desde varilla, cable desde alambre y marco modular desde placa reforzada).
- **Economía de construcción:** al demoler se devuelve el 100 %. Una cinta cuesta 1 unidad por cada 2 casillas.
- **Energía:** si la demanda supera la oferta, todas las máquinas se ralentizan en proporción. El quemador consume 2 de madera/min y el generador de carbón 15 de carbón/min.
- **Recolección y fabricación manual** (10/min y velocidad 0,1) evitan bloqueos pero son lentas; la Base solo admite entregas por cinta.
