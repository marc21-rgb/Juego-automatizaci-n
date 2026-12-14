# Aprendizajes (para hacer otro juego)

Máximo una página. Se va ampliando durante el trabajo.

## General (vale para cualquier juego y plataforma)
- **Datos primero.** Recetas, costes e hitos en JSON y un script de equilibrio antes de programar: encontró 4 problemas reales en 5 minutos (cifras que no daban la duración, nodos justos, niveles mal definidos).
- **Una especificación con cifras es un punto de partida.** Medirlas con un modelo barato (minutos-máquina, materias primas) evita sorpresas. Ojo: un modelo de duración se puede "ajustar" hasta dar lo que uno quiere; el usuario prefirió no inflar entregas y alargar con objetivos cortos.
- **Probar el script de comprobación rompiendo los datos a propósito**: si no falla, no vale.
- **Decisiones de diseño que evitan trampas**: la Base solo admite entregas por cinta (si no, el inventario inicial completa la primera fase).
- **Simulación separada del dibujado** y sin un nodo por objeto: es lo que permite 3000 objetos.
- **Normas del usuario a `CLAUDE.md` en cuanto las dice**, para que sobrevivan a una sesión nueva.

## Cómo trabajar con este usuario (desde el móvil)
- No tiene ordenador: todo se entrega por GitHub (Releases) y se prueba instalando el APK. Los secretos los crea él en la web de GitHub; dale los pasos exactos y una copia de seguridad privada.
- Quiere estimación de tiempo antes de cada paso y aviso inmediato de problemas y desvíos, con el motivo. Más de 30 min: 3 opciones y esperar (salvo que anule la regla).
- Quiere ahorro de uso: no sondear Actions en bucle; terminar el turno y decir qué se espera y cuándo avisar.
- Respuestas cortas, sin tablas largas; porcentaje de progreso cada pocos minutos cuando se le pide.
- Pide sinceridad: separar siempre "comprobado" de "no comprobado".

- **Que la CI haga de ojos:** pruebas automáticas + capturas de pantalla publicadas en Releases permiten ver el juego sin ordenador. Encontraron fallos que ningún test veía (ventanas mal colocadas, objetos invisibles).
- **Un "jugador automático" en los tests** (construye la línea mínima y comprueba que llega material a la Base) vale más que muchos tests sueltos: pilló un detalle de dirección de la última cinta.
- **Medir bien antes de optimizar:** `Performance.TIME_PROCESS` es el fotograma entero (con el dibujado por software del runner), no solo los scripts; cronometrar nuestras funciones por partes (`Prof`) y comparar antes/después en el mismo runner.
- **Una prueba de tamaños de pantalla automática** (7 tamaños x 6 pantallas, controles fuera o solapados) encontró 4 fallos reales en móviles de 360 dp que las capturas no mostraban.
- **Datos de la interfaz = verdad única:** los textos de pistas citaban botones que no existían ("OK"); revisar textos contra la interfaz real al final.

## Específico de Android y Godot
- **Firma:** una clave fija desde el primer APK; si se pierde o cambia, hay que desinstalar y se pierde la partida. Los secretos de GitHub no se pueden releer: guardar una copia fuera (Drive privado).
- **Registro de desarrollador de Android:** desde 30-sep-2026 obligatorio en Brasil, Indonesia, Singapur y Tailandia; 2027 más países. Comprobar la norma vigente antes de publicar.
- **Exportar a Android con Godot en CI:** hace falta activar `rendering/textures/vram_compression/import_etc2_astc` o la exportación falla. SDK 35, build-tools 35.0.1, NDK 28.1, JDK 17.
- **Sin Godot local** (este entorno no deja instalarlo): todo se prueba por CI. El registro completo de cada trabajo se lee con `gh api repos/O/R/actions/jobs/ID/logs` (vale aunque falle el informe). En YAML, un `heredoc` sangrado rompe el script: poner el código en un archivo aparte.
- **Versión de Godot:** comprobarla en la web; las búsquedas pueden ir un mes por detrás.
- **GDScript:** `var x := expr` falla si `expr` depende de una variable sin tipo (p. ej. `b` de un `for b in array_sin_tipo`); poner el tipo explícito. Los JSON dan decimales: normalizar con `int()`.
- **Interfaz en código:** `set_anchors_preset` NO ajusta márgenes; usar `set_anchors_and_offsets_preset`. Los temas no se heredan entre ramas hermanas: poner el tema en cada raíz de interfaz.
- **MultiMesh 2D con datos cambiados por buffer:** poner `RenderingServer.canvas_item_set_custom_rect` para evitar recortes; no usar `smoothstep` con bordes invertidos en shaders.
- **xvfb:** `window_set_size` no cambia la ventana si no se pone también `root.size`.
- **Escala en móvil:** modo de escalado desactivado + `content_scale_factor = dpi/160` hace que 48 en la interfaz sean 48 dp reales; con `canvas_items` los botones salen diminutos.
- **Dos APK desde un mismo flujo** (prueba con menú de depuración y final sin él) cambiando un JSON de datos entre exportaciones; `versionCode` 100+2n y 101+2n.
- **Hilo de simulación:** sincronizar (`sync()`) antes de que la interfaz lea o edite la simulación; refrescar la interfaz solo tras cada tick.
- En código, `set_anchors_preset(FULL_RECT)` deja el control con tamaño 0: hay que usar `set_anchors_and_offsets_preset`. Un `Label` con autoajuste de línea y sin ancho mínimo dentro de un panel que se ajusta a su contenido lo estira hacia abajo. Las dos cosas solo se vieron en las capturas, no en los tests: hay que mirar siempre las capturas.
