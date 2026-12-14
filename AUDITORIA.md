# Auditoría (14-dic-2026)

He revisado el código (`sim`, `world_view`, `hud`, `modals`), los datos (`data/*.json`, `docs/EQUILIBRIO.md`), el informe de CI (tests, humo y rendimiento) y las capturas. Los problemas están ordenados por impacto, y al lado de cada uno va la solución y su estado.

| # | Área | Problema (prueba) | Solución |
|---|---|---|---|
| 1 | Rendimiento | **Tirones periódicos.** El brillo de las cintas según su caudal obliga a redibujar en GDScript un trozo entero de cintas (400 casillas) cada 0,35 s. Un fotograma de proceso llega a 140 ms (CI, ejecución 30); a 60 FPS el presupuesto es 16 ms. | El caudal va a una textura de 200x200 que lee el shader de la cinta. Ya no hay que redibujar nada. |
| 2 | Visual | **El juego sigue con el diseño plano.** El diseño v2 (volumen, cintas animadas, máquinas que se mueven) solo se activa en la escena de muestra. | v2 por defecto en todo el juego. |
| 3 | Visual | **Los objetos de la cinta se solapan.** Miden 26 px y están separados 0,5 casillas, unos 18 px en isométrico. No se distinguen de lejos. | Separación de 1 casilla y velocidad doble: el caudal por minuto es el mismo (60/120/270). |
| 4 | Visual | **Todas las máquinas son la misma caja.** Solo cambia el dibujo de encima, y no se ve por dónde entra ni por dónde sale cada cinta. | Silueta y altura propias por tipo (chimenea, depósito, taladro, torre, etc.), más flechas de entrada y salida en las cintas que tocan una máquina. |
| 5 | Jugabilidad | **La cinta no se gira hacia la máquina.** El último tramo mira hacia donde iba el dedo. Si acaba al lado de la Base o de una máquina sin entrar en ella, no entrega nada. El test del bot tuvo que alargar la cinta hasta dentro de la Base. | El último tramo se gira solo hacia el edificio que tiene al lado. |
| 6 | Rendimiento | **Las máquinas animadas se dibujan en cada fotograma, todas**, también con la cámara lejos (hasta 500 cajas en GDScript), y encima de la caja fija. | Nivel de detalle: lejos (zoom < 0,55) no se animan, con un tope de 120 por fotograma. |
| 7 | Jugabilidad | **El primer objetivo es esperar.** Pide 8 de madera a 10 por minuto: unos 50 s sin hacer nada nada más empezar. | 3 de madera y recogida a mano a 20 por minuto. El resto del equilibrio no cambia. |
| 8 | Tamaño | **APK de 26 MB.** De ellos, 3,7 MB son la música en WAV sin comprimir. | Música en OGG Vorbis (unos 0,4 MB). |
| 9 | Prueba | **No hay una partida automática hasta la victoria.** Solo hay tests por partes y un bot que entrega placas. | Bot que recorre las 8 fases montando cadenas reales con cintas y entregas por cinta. |
| 10 | Prueba | **Solo se mide un fotograma suelto; no hay medida de memoria.** | Medida en ventanas de 120 fotogramas (media, p95 y máximo) y memoria estática. |
| 11 | Jugabilidad | **La fase 8 dura unas 3 h según el modelo,** casi un tercio del juego. | No cambio las entregas, que vienen de la especificación. Las mejoras a elegir y el ritmo ya ayudan. Lo reviso cuando haya partidas reales. |

Descartado por poco impacto o por riesgo: reescribir la simulación en C# o GDExtension (4,5 ms por tick sobre un presupuesto de 100 ms), sombras dinámicas y nuevos tipos de máquina.

**Medidas antes y después:** ver la sección «Resultados» al final, que se rellena con los datos de CI. Ninguna medida es de un móvil real: el runner de CI no tiene GPU y usa renderizado por software.

## Resultados (CI, mismo runner sin GPU; no es un móvil)
- **Scripts por fotograma** (escenario de 554 edificios y unos 1500 objetos en cinta): unos 1,2 ms antes y después, con un presupuesto de 16 ms. Antes, el redibujado del brillo de las cintas costaba 0,2 ms de media, pero llegaba en picos; ahora cuesta 0. El fotograma completo es casi todo dibujado por software del runner: p95 de 164 ms antes y 98 ms después en ese runner, una cifra que no sirve para un móvil.
- **Simulación:** 3,6-6 ms por tick en su propio hilo, con un presupuesto de 100 ms.
- **Memoria estática:** 67,5 MB antes y 67,3 MB después.
- **APK:** 26,5 MB (build 42). La música pasa de 3,7 MB en WAV a 0,37 MB en OGG. El de 26,0 MB del paso 0 todavía no llevaba audio ni casi nada del juego, así que no es comparable: casi todo el APK es el motor Godot.
- **Partida automática:** VICTORIA, con las 8 fases superadas, 0 errores y 92 min de juego simulado.
- **Interfaz:** 0 problemas en 7 tamaños x 6 pantallas. Tests: 43 de 43.
