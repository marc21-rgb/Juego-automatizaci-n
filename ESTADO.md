# Estado del proyecto

Última actualización: paso 1 completado a falta de tu OK (14-dic-2026). Siguiente: paso 2.

## Hecho
- Proyecto Godot mínimo (`project.godot`, `scenes/main.tscn`, pantalla de arranque con cuadrícula tenue).
- `export_presets.cfg` Android (arm64, sin Gradle, `com.marc21rgb.fabricas`).
- GitHub Actions (`.github/workflows/android.yml`): compila, firma, verifica la firma y publica el APK como prerelease en Releases.
- Clave de firma generada fuera del repositorio.

## Hecho (paso 1)
- `data/*.json`: items, buildings, recipes, milestones, map, start, balance_model.
- `tools/balance.py` (Python, solo biblioteca estándar): integridad, obtenibilidad, bloqueos, mapa y duración. Informe en `docs/EQUILIBRIO.md`; cambios y motivos en `docs/CAMBIOS_EQUILIBRIO.md`. Se ejecuta también en Actions (job `equilibrio`).
- Resultado: 0 errores, duración estimada 12 h 01 min con fases cada vez más largas.
- Ajustadas las entregas de las fases 3–7 y los nodos de hierro y carbón (ver `docs/CAMBIOS_EQUILIBRIO.md`).

## Hecho (pasos 2-6, encargo "terminar el juego", 14-dic-2026)
- Núcleo `scripts/sim/` (Sim sin nodos, SimRunner en hilo a 10 ticks/s), datos en `data/*.json`, 40 objetivos cortos, 8 mejoras (1 de 3 por fase).
- Vista `scripts/view/` (isométrica y cenital, cintas con interpolación en MultiMesh, luz, efectos), entrada táctil (pellizco, arrastre, trazado de cintas, copiar/pegar, demoler, deshacer).
- Interfaz `scripts/ui/` (objetivo+tutorial, energía, menú de construcción, panel de máquina con recetas, almacén y fabricación manual, libro de recetas con calculadora, mejoras, menú, resumen de producción, depuración solo en compilación de prueba).
- Audio propio (`tools/make_audio.py` -> `assets/audio/*.wav`): 4 capas de música que se suman por fase y 12 efectos.
- Guardado JSON en `user://` (3 ranuras, autoguardado cada minuto y al salir/pausar, ranuras separadas en la compilación de prueba).
- CI: tests GUT, equilibrio, prueba de humo con 556 edificios y ~3900 objetos de cinta (8 ms por tick en el runner), 11 capturas en Releases (`ci-informe`).

## Estado de las comprobaciones (se actualiza en cada ejecución)
- Tests GUT: ver `ci-informe` (última: 36/37, el que falló era copiar/pegar y se corrigió).
- Prueba de humo: la escena principal arranca sin errores de script en el runner; falta comprobar en móvil.
- Pendiente de comprobar en móvil real: rendimiento, táctil, sonido, tamaño de botones.

## Pendiente (paso 0)
- (Paso 0 terminado: la compilación 3 se instaló y arrancó en el móvil del usuario.)
- Primera compilación sin verificar. Los logs de Actions no se leen desde la sesión; se usa el registro en Releases.
- Secretos de firma creados por el usuario (14-dic-2026); copia de seguridad en su Drive.

## Pendiente (siguientes pasos)
Ver sección 8 de `juego_fabricas_prompt.md`: 1 datos JSON y script de equilibrio; 2 cuadrícula/minero/cinta/fundidora/constructor con GUT; 3 Base, energía, guardado; 4 fases 1–3; 5 fases 4–7; 6 interfaz/tutorial/sonido/rendimiento; 7 APK final e instrucciones.

## Secretos de GitHub necesarios (Settings > Secrets and variables > Actions)
- `ANDROID_KEYSTORE_BASE64`: keystore codificado en base64.
- `ANDROID_KEYSTORE_PASSWORD`: contraseña del keystore (la misma para la clave).
- `ANDROID_KEY_ALIAS`: `lumen`.

## Decisiones
- Nombre provisional del juego: **Lumen** (se puede cambiar sin afectar al paquete).
- Paquete fijo: `com.marc21rgb.fabricas` (elegido por el usuario).
- Godot **4.8** (estable del 10-dic-2026, confirmada por búsqueda web) fijado en `GODOT_VERSION` del flujo. Los requisitos de SDK/NDK de Android para 4.8 no se han podido confirmar: el flujo usa NDK 28.1 y build-tools 35.0.1 (los de 4.6); si falla, mirar el registro.
- Registro de fallos: si la compilación falla, el flujo publica un prerelease `fallo-buildN` con el registro adjunto y las últimas líneas en las notas. Se lee con `gh api repos/marc21-rgb/Juego-automatizaci-n/releases`.
- Render GL Compatibility (mejor compatibilidad y rendimiento en gama media), orientación horizontal.
- Si faltan secretos el flujo falla a propósito: nunca se firma con clave de depuración, porque cambiar de firma obliga a desinstalar y pierde la partida.
- `versionCode` = 100 + nº de ejecución, siempre creciente.
- Android: el registro de desarrollador es obligatorio desde 30-sep-2026 solo en Brasil, Indonesia, Singapur y Tailandia; en 2027 se amplía. En España/Latinoamérica (salvo Brasil) se puede instalar con el flujo avanzado. Revisar la norma antes de la versión final.

- La Base solo acepta entregas por cinta (decisión del paso 1).
- El modelo de duración limita el crecimiento a 500 edificios; a partir de ahí hay que mejorar, no ampliar.

## Fallos conocidos
- Compilación 2 falló por falta de ETC2/ASTC (corregido en compilación 3).
- Pendiente comprobar en la siguiente versión que se actualiza encima sin desinstalar (misma firma).

## Diseño v2 y adaptación a móviles (14-dic-2026)
- Escena de muestra (`tools/design_sample.gd`): cintas animadas, objetos con volumen, máquinas que se mueven y brillan, animación al construir/entregar/desbloquear. Capturas, GIF y hoja de fotogramas en la release `ci-informe`. **Pendiente del visto bueno del usuario**: el diseño v2 sigue tras la bandera `design_v2` y NO es el de la APK todavía.
- Resolución: el usuario aclaró que NO se fija 1080x2400; la interfaz se adapta a cualquier móvil y orientación (orientación libre por sensor, escala por densidad de pantalla).
- `tools/layout_check.gd` (CI): 7 tamaños (360-923 dp, vertical y horizontal) x 6 pantallas (normal, construir, almacén, recetas, menú, cartel de fase): 0 problemas de controles fuera de pantalla o solapados. Solo se comprueba en un emulador de pantalla (xvfb), no en un móvil real.
- No comprobado aún: fluidez a 60 FPS en móvil real, toque, sonido, vídeo mp4 (ffmpeg no disponible en el runner; se usa GIF).

## MEJORAS.md aplicado (14-dic-2026)
Auditoría en `AUDITORIA.md`. Hecho: diseño v2 por defecto; objetos de cinta más grandes, separados una casilla y con contorno; siluetas y colores propios por máquina; flechas de entrada y salida; brillo de cintas por textura (sin redibujar); nivel de detalle de las máquinas animadas; avisos de atasco solo los visibles; paneles opacos; cinta que se gira sola hacia el edificio de al lado; arranque sin espera; música en OGG; partida automática (`tools/autoplay.gd`) y perfilado por partes en CI.
Lista de `MEJORAS.md`:
1. Partida automática hasta la victoria: COMPROBADA (8 fases, 0 errores, 92 min de juego simulado). Regala los materiales de construcción e inyecta los ingredientes en las cintas de entrada.
2. Controles táctiles: NO comprobados en un móvil real; solo la lógica, por tests.
3. Guardar y cargar: tests de guardado y carga. Que actualizar el APK no borre la partida NO está comprobado en un móvil (misma firma y mismo paquete, así que debería conservarse).
4. Capturas sin textos cortados: prueba de tamaños con 0 problemas; las capturas son de pantallas y fases sueltas, no de cada fase.
5. Rendimiento con 500 edificios: medido en el runner de CI, no en un móvil.
6. Versión final sin menú de depuración: el flujo genera dos APK (prueba y final).

APK final: release `v1.0.0-build42` (`-final` sin menú de depuración, comprobado en su `data/build.json`; `-prueba` con él). 26,5 MB.

## Objetivos que comprueban de verdad y pulido final (14-dic-2026, tras probarlo el usuario)
- Problema que contó el usuario: se podía pasar un paso haciéndolo mal (p. ej. una Fundidora suelta) y el juego no se daba cuenta.
- Ahora los objetivos de «Construye…» solo cuentan las máquinas de producción y extracción que ya han fabricado algo (`Bld.made`, se guarda en la partida). Generadores y logística cuentan al colocarlos (el objetivo siguiente pide encenderlos).
- `Sim.objective_problem()` explica en el panel del objetivo, en rojo, qué falla: sin receta, no le llega material, salida atascada, sin energía o sin combustible, nada fabrica la pieza pedida, o se fabrica pero no llega a la Base (tras 25 s sin avanzar).
- Las máquinas sin receta y los extractores fuera de yacimiento cuentan ya como atascos. Cuando aparece un atasco nuevo sale un aviso (como mucho uno cada 30 s) que manda tocar «Atascos».
- Pulido: icono de Android (normal y adaptativo) y pantalla de arranque propios (`tools/make_icon.py`); vibración corta al pulsar, al cumplir un objetivo y al pasar de fase, desactivable; opción de ahorro de batería (30 FPS); aviso discreto «Partida guardada»; todos los botones con clic y animación al pulsar; ventanas con animación al abrir; pantalla de créditos; victoria con estadísticas de la fábrica; versión visible en el menú.
- Tests nuevos: objetivo de construir con máquina suelta frente a cadena bien hecha, explicación de «ninguna máquina fabrica…», máquina sin receta en Atascos. Pantallas de créditos y victoria añadidas a la comprobación de adaptación.
- Pendiente de decidir con el usuario (más grande): pantalla de título con «Continuar / Nueva partida», fundido al cargar partida y tipografía propia para títulos.
- Resultado (APK v1.0.0-build47): 46/46 tests, partida automática VICTORIA (0 errores), adaptación 0 problemas (ahora 8 pantallas × 7 tamaños). Comprobado dentro del APK final: icono nuevo (normal y adaptativo), permiso de vibración, sin menú de depuración. Sin probar en móvil: vibración, ahorro de batería, aspecto real del icono en el lanzador.

## Pantalla de título, fundidos y letra de títulos (14-dic-2026, pedido por el usuario)
- `scripts/ui/title_screen.gd`: al abrir el juego, el mundo de fondo oscurecido con la cámara a la deriva; logo que late, «LUMEN» con la letra de títulos, «Continuar» (con fase y tiempo jugado), «Nueva partida» (pide tocar dos veces si hay partida), «Créditos» y versión. La simulación está en pausa y la puesta al día por tiempo fuera se hace al pulsar «Continuar». El botón Atrás de Android en el título guarda y sale. En pantallas bajas se quita el logo y se encoge el título.
- Fundido a oscuro al cargar una partida y al empezar una nueva (`main.fade_do`); la interfaz aparece con fundido al salir del título; las ventanas ya se abrían con fundido y ahora con un pequeño rebote.
- Letra de títulos «Kenney Future» (CC0, anotada en CREDITS.md): fase actual, cartel de fase, títulos de ventanas, título y créditos. El texto normal sigue con Open Sans.
- Herramientas: `skip_title` en smoke, diseño y adaptación; la pantalla de título se comprueba en la prueba de adaptación (estado «titulo») y sale en las capturas de diseño (`07_titulo`).
- Resultado (APK v1.0.0-build51): 46/46 tests, partida automática VICTORIA, adaptación 0 problemas en 9 pantallas × 7 tamaños (incluida la de título). Capturas revisadas: título centrado y a pantalla completa; cartel de fase en una línea. Sin probar en móvil: el fundido al cargar y la deriva de la cámara en el título.

## Objetos y cintas en 3D, pulido gráfico (14-dic-2026, pedido por el usuario)
- Objetos de cinta: cada uno es un relieve en 3D isométrico (shader `ITEM3D`: huella + altura, recorrido vertical con 12 pasos y 3 de afinado), con cara de arriba iluminada según su inclinación, laterales más oscuros, contorno claro y sombra. Color propio por objeto en `data/items.json`. Hoja de muestra: `tools/item_sheet.gd` → `dis_objetos.png` en el informe de CI.
- Cintas en 3D: sombra en el suelo, bancada de 7 px con laterales metálicos y raíles de 9,5 px, banda de goma con listones que avanzan a la velocidad real, flecha tenue, tapas con rodillo en los extremos sueltos. Divisores y fusionadores elevados a la misma altura. Los objetos van 7 px más arriba (`lift_px` en el shader).
- Pulido: sombras suaves bajo los edificios, humo en las máquinas con chimenea mientras trabajan, chispas al entregar a la Base, suelo con variación suave y piedrecitas, la cámara se desliza al ir a un atasco, vibración corta al construir.
- Rendimiento (servidor, dibujado por software, no es un móvil): fotograma normal 64,7 ms frente a 68,5 ms del diseño antiguo; de lejos 62,9 frente a 42,5 ms por el shader de objetos 3D, así que de lejos ahora usa menos pasos (12/8/5 según el zoom). 46/46 tests, victoria en la partida automática, adaptación 0 problemas.
- APK v1.0.0-build56. Con menos pasos de lejos el servidor no mejora (lejos 68 ms, normal 70 ms; el dibujado por software no se parece a una GPU de móvil). Sin medir en un móvil real.

## Moverse con dos dedos al construir (14-dic-2026, pedido por el usuario)
- Con una herramienta activa (cintas, construir, demoler, copiar), un dedo traza o coloca y dos dedos mueven la vista. El zoom con dos dedos solo empieza si los dedos se separan o se juntan más de un 12 %, para poder deslizar sin hacer zoom sin querer. Si se levanta uno de los dos dedos, el otro sigue moviendo la vista y nunca pone cintas. Los textos de ayuda de cada herramienta lo explican.
- Sin probar en un móvil real (los gestos táctiles no se pueden simular en el servidor).

## Cintas en las curvas y conexiones visibles (14-dic-2026, capturas del usuario)
- Fallo visto en el móvil: en las curvas cada media cinta pintaba sus laterales y algunos quedaban encima de la banda. Ahora cada casilla de cinta es una sola pieza: brazos de entrada y salida, cuadrado central con laterales solo en los lados cerrados, laterales de atrás antes de la banda y los de delante después. Las casillas y los trozos se dibujan por diagonales (lo de delante, después).
- Conexiones: flecha verde que late entre dos máquinas pegadas cuando una le pasa material a la otra (máx. 150 en pantalla, solo con zoom normal o cerca). Así se ve si están conectadas.
