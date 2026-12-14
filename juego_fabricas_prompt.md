# Encargo para Claude Code: juego de fábricas 2D para Android

Crea un juego completo de automatización, inspirado en el género de Satisfactory y Factorio, con nombre, gráficos y contenido propios. Este documento es la especificación. Trabaja por fases, guarda el progreso con git y no des una fase por terminada sin probarla.

## 1. Tecnología

- Godot, última versión estable (4.8 a diciembre de 2026), con GDScript. Fija la versión en el proyecto y en GitHub Actions. Exportación a APK para Android.
- GUT (licencia MIT) para los tests.
- Gráficos propios (ver "Estética"). Anota en `CREDITS.md` las licencias de todo lo que no sea tuyo.
- Estética minimalista y futurista: fondo azul casi negro, cuadrícula tenue, edificios como formas geométricas planas con borde de neón e icono simple. Un color por recurso (también distinguible por su forma), brillo suave en máquinas activas, objetos como pequeños símbolos luminosos, paneles translúcidos, tipografía sans fina y legible, animaciones cortas y sonido electrónico discreto. Enséñame una pantalla de muestra antes de dibujar el resto.
- Trabajo desde el móvil y no tengo ordenador para esto: configura GitHub Actions para compilar el APK en cada fase y publicarlo en Releases, desde donde lo descargaré e instalaré. Usa siempre la misma firma (guardada como secreto, nunca en el repositorio) para poder actualizar sin perder la partida.
- Recetas, edificios e hitos en archivos JSON dentro de `data/`, nunca escritos en el código.
- Simulación a 10 ticks por segundo, separada del dibujado. No uses un nodo ni físicas por cada objeto de las cintas.
- Objetivo: 60 FPS con 500 edificios y 3000 objetos en un móvil de gama media.

## 2. Cómo se juega

Extraer recursos -> transportarlos -> transformarlos -> entregar piezas a la Base -> desbloquear máquinas y recetas -> ampliar la fábrica.

- No hay dinero: la economía son las piezas.
- No hay enemigos.
- Mapa en cuadrícula de 200x200, generado con semilla. Hierro y madera cerca de la Base; cobre y piedra a media distancia; carbón más lejos; petróleo en los bordes. Los yacimientos son infinitos, de pureza baja (x0,5), normal (x1) o alta (x2).
- Inicio: 50 placas, 50 varillas, recolección manual de mineral y madera y fabricación manual lenta, para que el jugador nunca quede bloqueado.
- Demoler devuelve el 100 % del coste.

## Vista isométrica

- Lógica en cuadrícula cuadrada y dibujado isométrico (2.5D).
- Edificios bajos; semitransparentes los que tapen cintas u objetos al construir.
- Botón para alternar con vista desde arriba. La casilla tocada se resalta antes de confirmar.
- Ordena bien la profundidad de edificios, cintas y objetos.

## Lo que lo hace único y engancha

- Red de luz: el mapa empieza a oscuras y cada zona se ilumina al recibir energía. Las cintas brillan según su caudal y la Base cambia de aspecto en cada fase.
- Objetivos cortos (de 3 a 10 minutos) entre entregas, con recompensas visibles.
- Al completar cada fase, elige 1 de 3 mejoras (por ejemplo, cintas más rápidas, menos consumo o más extracción). El equilibrio debe funcionar con cualquier elección.
- Celebración breve al desbloquear algo y resumen de producción al volver.
- Sin anuncios, compras ni esperas artificiales.

## Jerarquía de materiales

- Nivel 0, recursos: hierro, cobre, piedra, madera, carbón, petróleo.
- Nivel 1, materiales: lingotes de hierro, cobre y acero; plástico; goma.
- Nivel 2, piezas básicas: placa, varilla, tornillo, alambre, cable, hormigón, viga, tubo.
- Nivel 3, componentes: placa reforzada, rotor, marco modular, estátor, circuito.
- Nivel 4, avanzados: motor, ordenador, marco pesado.
- Final: Portal.

Cada nivel se fabrica con los anteriores. Incluye en el juego un árbol visual que muestre de qué se compone cada pieza.

## 3. Edificios

| Edificio | Fase | Energía (MW) | Coste |
|---|---|---|---|
| Minero Mk1 (30/min) | 0 | 5 | 10 placa, 5 varilla |
| Fundidora | 0 | 4 | 8 varilla |
| Constructor (1 entrada) | 0 | 4 | 8 placa, 4 varilla |
| Quemador (da 20 MW, 2 madera/min) | 0 | - | 10 placa |
| Leñador (15 madera/min, junto a árboles que no se agotan) | 0 | - | 5 placa, 5 varilla |
| Cinta Mk1 (60/min), por 2 casillas | 0 | - | 1 placa |
| Divisor, fusionador, puente, almacén | 1 | - | 4 placa |
| Ensambladora (2 entradas) | 2 | 15 | 10 placa, 20 cable, 10 hormigón |
| Cinta Mk2 (120/min), por 2 casillas | 2 | - | 1 placa reforzada |
| Generador de carbón (da 75 MW, 15 carbón/min) | 3 | - | 10 placa reforzada, 10 rotor, 30 cable |
| Fundición de acero | 3 | 16 | 10 rotor, 10 placa reforzada, 20 hormigón |
| Minero Mk2 (60/min) | 4 | 12 | 10 placa reforzada, 20 tubo |
| Extractor de petróleo (60/min) | 5 | 40 | 10 motor, 20 viga |
| Refinería | 5 | 30 | 10 motor, 20 tubo, 30 hormigón |
| Cinta Mk3 (270/min), por 2 casillas | 5 | - | 1 tubo |
| Fabricante (4 entradas) | 6 | 55 | 10 marco modular, 20 motor, 50 plástico |

Si la demanda eléctrica supera la producción, todas las máquinas van más lentas en proporción (sin apagón total).

## 4. Recetas (cantidades por minuto)

| Fase | Máquina | Entrada | Salida |
|---|---|---|---|
| 0 | Fundidora | 30 mineral de hierro | 30 lingote de hierro |
| 0 | Constructor | 30 lingote de hierro | 20 placa |
| 0 | Constructor | 15 lingote de hierro | 15 varilla |
| 1 | Fundidora | 30 mineral de cobre | 30 lingote de cobre |
| 1 | Constructor | 10 varilla | 40 tornillo |
| 1 | Constructor | 15 lingote de cobre | 30 alambre |
| 1 | Constructor | 60 alambre | 30 cable |
| 1 | Constructor | 45 piedra | 15 hormigón |
| 2 | Ensambladora | 30 placa + 60 tornillo | 5 placa reforzada |
| 2 | Ensambladora | 20 varilla + 100 tornillo | 4 rotor |
| 3 | Fundición | 45 mineral de hierro + 45 carbón | 45 lingote de acero |
| 3 | Constructor | 60 lingote de acero | 15 viga |
| 3 | Constructor | 30 lingote de acero | 20 tubo |
| 3 | Ensambladora | 3 placa reforzada + 12 varilla | 2 marco modular |
| 4 | Ensambladora | 15 tubo + 40 alambre | 5 estátor |
| 4 | Ensambladora | 10 rotor + 10 estátor | 5 motor |
| 5 | Refinería | 30 petróleo | 20 plástico |
| 5 | Refinería | 30 petróleo | 20 goma |
| 5 | Ensambladora | 30 cable + 15 goma | 5 circuito |
| 6 | Fabricante | 10 circuito + 20 cable + 18 plástico + 50 tornillo | 2,5 ordenador |
| 6 | Fabricante | 10 marco modular + 30 tubo + 40 hormigón + 10 viga | 2 marco pesado |

## 5. Progresión (entregas a la Base)

| Fase | Entrega | Desbloquea |
|---|---|---|
| 0 | 50 placa, 50 varilla | Fase 1 |
| 1 | 100 placa, 200 tornillo, 100 cable, 100 hormigón | Fase 2 |
| 2 | 50 placa reforzada, 40 rotor | Fase 3 |
| 3 | 200 viga, 200 tubo, 50 marco modular | Fase 4 |
| 4 | 100 motor, 100 marco modular | Fase 5 |
| 5 | 200 circuito, 300 goma, 300 plástico | Fase 6 |
| 6 | 100 ordenador, 50 marco pesado | Fase 7 |
| 7 | 300 motor, 200 ordenador, 150 marco pesado | Portal: victoria y modo libre |

## 6. Interfaz táctil

- Arrastrar para mover la cámara y pellizcar para el zoom.
- Menú inferior de construcción, con vista previa, rotación y confirmación.
- Cintas trazadas arrastrando el dedo, con giros automáticos.
- Modo demoler y copiar/pegar zonas.
- Al tocar una máquina: receta, producción, eficiencia y motivo del parón.
- Panel de energía, libro de recetas con calculadora de ratios y objetivo actual siempre visible.
- Tutorial en la fase 0. Texto en español. Botones de 48 dp como mínimo.
- Autoguardado cada minuto y al salir, con 3 ranuras. Sonido con control de volumen.

## 7. Equilibrio

Antes de programar la interfaz, escribe un script que lea `data/` y compruebe:

1. Todo coste y toda receta se puede obtener con lo desbloqueado hasta ese momento.
2. Ninguna fase provoca un bloqueo.
3. Los nodos del mapa bastan para terminar.
4. Duración estimada de cada fase. Objetivo total: entre 10 y 20 horas, con fases cada vez más largas.

Ajusta las cantidades si no se cumple y explica los cambios. Las cifras de este documento son un punto de partida sin probar.

## Continuidad y pruebas

- Mantén `ESTADO.md` (hecho, pendiente, fallos y decisiones) y un `CLAUDE.md` que obligue a leerlo, para retomar el trabajo en una sesión nueva.
- Incluye un menú de depuración en las versiones de prueba para dar recursos, saltar de fase y acelerar el tiempo. Usa una ranura aparte y quítalo de la versión final.
- Actualizar el APK no debe romper las partidas guardadas.
- Si algo es ambiguo, decide tú, anótalo y sigue. Pregúntame solo si cambia mucho el juego.
- Cuando te cuente fallos o algo aburrido tras probarlo, corrígelo antes de avanzar.
- Android exige registrar al desarrollador para instalar APK con normalidad en algunos países, y se irá ampliando desde 2027. Consulta la norma vigente, dime cómo me afecta y no fijes el identificador del paquete ni la firma sin explicármelo.

## Cómo informarme

- Antes de cada paso, dime cuánto crees que vas a tardar. Es una estimación: si cambia mucho, avísame.
- Avísame de cualquier problema en cuanto aparezca, y de cualquier rodeo o cambio respecto a este documento, con el motivo.
- Si algo va a llevar mucho tiempo (más de 30 minutos), pregúntame antes de empezarlo y dame siempre 3 opciones: **rápida**, **completa** y **recomendada**, cada una con su tiempo estimado, qué incluye y qué se pierde. Espera mi respuesta. Esta regla tiene prioridad sobre "decide tú".

## 8. Orden de trabajo

0. Proyecto vacío que ya genere un APK instalable con GitHub Actions.
1. Datos JSON y script de equilibrio.
2. Cuadrícula, minero, cinta, fundidora y constructor, con tests.
3. Base, entregas, energía y guardado.
4. Fases 1 a 3.
5. Fases 4 a 7.
6. Interfaz, tutorial, sonido y rendimiento.
7. APK e instrucciones para instalarlo en el móvil.

Al terminar cada paso, dime qué funciona, qué falta y cómo probarlo.

## Prioridad: aspecto y animación (añadido el 14-dic-2026, por el usuario)
El aspecto de los objetos en la cinta, las animaciones y el diseño son **prioridad, no un extra**.
- Objetos isométricos, centrados en la cinta, con forma y color propios según la pieza, reconocibles de lejos.
- Movimiento fluido, sin saltos ni efecto escalera.
- Cintas animadas, y máquinas con volumen que se muevan y brillen al trabajar.
- Animaciones al construir, entregar y desbloquear.
- Nada del juego tapa carteles ni menús, y la interfaz se adapta a cualquier móvil y orientación (aclaración del usuario, 14-dic-2026: 1080x2400 vertical es solo una resolución de prueba, no una obligación; no fijar la resolución). Ningún elemento puede quedar fuera de pantalla ni tapado en ningún tamaño.
- Método: primero una escena de muestra con capturas y una animación corta, revisadas por Claude antes de enseñarlas. **Esperar el visto bueno del usuario antes de aplicar ese diseño a todo el juego**; mientras, seguir con lo demás.
