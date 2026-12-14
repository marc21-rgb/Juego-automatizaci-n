# Estado del proyecto

Última actualización: paso 0 (14-dic-2026).

## Hecho
- Proyecto Godot mínimo (`project.godot`, `scenes/main.tscn`, pantalla de arranque con cuadrícula tenue).
- `export_presets.cfg` Android (arm64, sin Gradle, `com.marc21rgb.fabricas`).
- GitHub Actions (`.github/workflows/android.yml`): compila, firma, verifica la firma y publica el APK como prerelease en Releases.
- Clave de firma generada fuera del repositorio.

## Pendiente (paso 0)
- El usuario debe crear los 3 secretos de GitHub (ver abajo) y confirmar que el APK se instala.
- Primera compilación sin verificar: no se pueden leer los logs de Actions desde la sesión de Claude.

## Pendiente (siguientes pasos)
Ver sección 8 de `juego_fabricas_prompt.md`: 1 datos JSON y script de equilibrio; 2 cuadrícula/minero/cinta/fundidora/constructor con GUT; 3 Base, energía, guardado; 4 fases 1–3; 5 fases 4–7; 6 interfaz/tutorial/sonido/rendimiento; 7 APK final e instrucciones.

## Secretos de GitHub necesarios (Settings > Secrets and variables > Actions)
- `ANDROID_KEYSTORE_BASE64`: keystore codificado en base64.
- `ANDROID_KEYSTORE_PASSWORD`: contraseña del keystore (la misma para la clave).
- `ANDROID_KEY_ALIAS`: `lumen`.

## Decisiones
- Nombre provisional del juego: **Lumen** (se puede cambiar sin afectar al paquete).
- Paquete fijo: `com.marc21rgb.fabricas` (elegido por el usuario).
- Godot **4.6.2** fijado en `GODOT_VERSION` del flujo. Desvío de la especificación (4.8): desde la sesión solo se pudo confirmar la serie 4.6; subir la versión es cambiar esa variable y probar.
- Render GL Compatibility (mejor compatibilidad y rendimiento en gama media), orientación horizontal.
- Si faltan secretos el flujo falla a propósito: nunca se firma con clave de depuración, porque cambiar de firma obliga a desinstalar y pierde la partida.
- `versionCode` = 100 + nº de ejecución, siempre creciente.
- Android: el registro de desarrollador es obligatorio desde 30-sep-2026 solo en Brasil, Indonesia, Singapur y Tailandia; en 2027 se amplía. En España/Latinoamérica (salvo Brasil) se puede instalar con el flujo avanzado. Revisar la norma antes de la versión final.

## Fallos conocidos
- Ninguno confirmado aún (sin primera compilación).
