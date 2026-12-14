# Instrucciones para Claude Code

**Antes de hacer nada, lee `ESTADO.md` y `juego_fabricas_prompt.md`** (la especificación). `ESTADO.md` dice qué está hecho, qué falta, los fallos conocidos y las decisiones tomadas.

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
