# Instrucciones para Claude Code

**Antes de hacer nada, lee `ESTADO.md`, `MEJORAS.md` y `juego_fabricas_prompt.md`** (la especificación). `MEJORAS.md` (14-dic-2026) complementa la especificación y manda si se contradicen: auditoría primero (`AUDITORIA.md`), no esperar visto bueno para nada (enseñar muestras y seguir), lista de comprobación final. `ESTADO.md` dice qué está hecho, qué falta, los fallos conocidos y las decisiones tomadas.

Reglas permanentes (resumen de la especificación):
- Responde y escribe la interfaz del juego en español.
- Antes de cada paso, estima cuánto tardarás. Si va a pasar de 30 min, pregunta con 3 opciones (rápida, completa, recomendada) y espera.
- Avisa de problemas y de cualquier desvío de la especificación, con el motivo.
- Datos de juego (recetas, edificios, hitos) en `data/*.json`, nunca en el código.
- Simulación a 10 ticks/s separada del dibujado; sin un nodo por objeto de cinta.
- Nunca subas claves, keystores ni contraseñas al repositorio.
- El identificador de paquete `com.marc21rgb.fabricas` y la firma son definitivos: no cambiarlos.
- No des un paso por terminado sin probarlo. Actualiza `ESTADO.md` al acabar cada paso.
- Desarrolla en la rama indicada por la sesión; no abras PR salvo que se pida.

## Ahorro de uso (norma del usuario)
- Cuando haya que esperar a GitHub Actions, no lo consultes en bucle: termina el turno, di qué estás esperando y cuándo debe avisarte el usuario para seguir.
- No releas archivos ni repitas búsquedas sin necesidad.
- Muestra solo las partes útiles de los registros.

## Recursos de terceros (norma del usuario)
- Se pueden usar librerías y packs gratuitos con licencia CC0 o MIT si mejoran el resultado y encajan con la estética.
- Anótalos siempre en `CREDITS.md` (nombre, autor, licencia, origen).
- Enseña una muestra al usuario antes de usarlos en todo el juego.

## Encargo de terminar el juego (norma del usuario, 14-dic-2026)
- Solo para este encargo: no preguntar ni dar 3 opciones; hacer todos los pasos seguidos y con la opción completa. Para cambios posteriores, la regla de las 3 opciones vuelve a valer.
- Dar al usuario una línea de porcentaje de progreso en cada punto de control (aprox. cada 5 min de trabajo).
- No inflar las entregas para llegar a 10 h: el reto es diseñar y optimizar; usar objetivos cortos con premio.
- Al final: APK completo e informe sincero de qué está comprobado y qué no.
- Mantener `APRENDIZAJES.md` (máx. una página: general vs. Android/Godot, qué funcionó, qué falló, cómo trabajar con el usuario desde el móvil): anotar durante el trabajo, no solo al final.

## Prioridad de diseño (norma del usuario, 14-dic-2026)
- El aspecto de los objetos en la cinta, las animaciones y el diseño son prioridad, no un extra (detalle en `juego_fabricas_prompt.md`, sección "Prioridad: aspecto y animación").
- Objetos isométricos centrados en la cinta, con forma y color propios, reconocibles de lejos; movimiento fluido sin saltos; cintas animadas; máquinas con volumen que se mueven y brillan; animaciones al construir, entregar y desbloquear.
- Nada tapa carteles ni menús; la interfaz se adapta a cualquier móvil y orientación (aclaración del usuario, 14-dic-2026: 1080x2400 vertical es solo una resolución de prueba, no una obligación; no fijar la resolución). Ningún elemento puede quedar fuera de pantalla ni tapado en ningún tamaño.
- Primero escena de muestra (capturas + animación corta), revisada por Claude antes de enseñarla. Desde `MEJORAS.md` ya no se espera el visto bueno: se enseña la muestra y se sigue.
