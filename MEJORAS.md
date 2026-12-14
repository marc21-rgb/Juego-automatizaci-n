# Instrucciones para terminar el juego

Complementa `juego_fabricas_prompt.md`. Si algo se contradice, manda este archivo. No deshagas lo que ya funciona. Léelo entero, añade su referencia a `CLAUDE.md` y sigue.

## Forma de trabajar

- Solo para terminar el juego: no preguntes ni ofrezcas 3 opciones; usa la completa y haz todos los pasos seguidos. Para cambios posteriores vuelve la regla de las 3 opciones.
- No esperes mi visto bueno para nada: enséñame muestras y sigue.
- Trabajo desde el móvil. Pídeme solo lo que no puedas hacer tú, con pasos exactos.
- Una línea de progreso en cada punto de control, con el porcentaje aproximado.
- Ahorra uso: no consultes GitHub Actions en bucle, no releas sin necesidad y muestra solo lo útil de los registros.
- Guarda `ESTADO.md` a menudo.

## Primero: auditoría y mejora (obligatorio)

Antes de añadir nada, analiza el proyecto entero: código, datos, rendimiento y capturas. No des por bueno lo ya hecho. Escribe en `AUDITORIA.md`, en una página, los problemas ordenados por impacto. Después aplícalos sin esperarme:

1. **Visual:** una mejora grande y evidente, con capturas de antes y después.
2. **Jugabilidad:** quita fricción, espera y confusión; mejora el ritmo y las recompensas.
3. **Optimización:** mide antes y después (tiempo por fotograma, simulación, memoria y tamaño del APK) y corrige los cuellos de botella.

El objetivo es **terminar cuanto antes** sin perder calidad: reutiliza lo que funciona, no reescribas por gusto, descarta lo de poco impacto y cierra cada mejora antes de empezar otra.

## Diseño (prioridad alta)

- Minimalista, futurista e isométrico, con la red de luz.
- Objetos en las cintas: grandes, separados, centrados, con forma y color propios. Se reconocen sin ampliar. Movimiento fluido, sin efecto escalera.
- Máquinas con volumen y altura, silueta distinta cada una, partes móviles y brillo al trabajar. Se ve dónde entra y sale cada cinta.
- Animaciones al construir, producir, entregar y desbloquear.
- Banda sonora propia o CC0 que acompañe el progreso, efectos de sonido y volumen separado para cada cosa.
- Texto legible y botones de 48 dp como mínimo, en vertical a 1080x2400. Nada del mundo tapa carteles ni menús.
- Puedes usar librerías y packs CC0 o MIT, anotados en `CREDITS.md`.
- Muestra para enseñarme (sin parar a esperar): un fotograma a tamaño completo y una animación corta, con máquinas conectadas por cintas.

## Que sea fácil y enganche

- Sesiones de 5 a 15 minutos, con reto por diseñar y optimizar, no por esperar.
- No infles entregas para llegar a 10 horas.
- Objetivos cortos con premio y mejoras a elegir.
- Cintas automáticas arrastrando, copiar líneas, deshacer y aviso claro de cada atasco.
- Tutorial corto, jugando.

## Antes de decir que está terminado

Comprueba cada punto y marca cuáles no has podido verificar:

1. Una partida automática recorre todas las fases hasta la victoria sin bloqueos.
2. Los controles táctiles funcionan: construir, trazar cintas, demoler, copiar, deshacer, zoom y menús.
3. Guardar, cerrar y cargar conserva la fábrica; actualizar el APK no borra la partida.
4. Capturas de cada pantalla y fase sin textos cortados ni solapados.
5. Rendimiento medido con 500 edificios. Di si la medida no es de un móvil real.
6. La versión final no incluye el menú de depuración.

## Al terminar

- APK en Releases y lista sincera de lo comprobado y lo no comprobado.
- `APRENDIZAJES.md` de una página como máximo, útil para otro juego aunque sea distinto o para PC, separando lo general de lo específico de Android y Godot.
