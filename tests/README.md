# Pruebas headless

## Requisitos

- Godot 4.7.2 estable. El runner lo detecta desde `PATH`, desde
  `DEATHDOKU_GODOT_EXECUTABLE` o desde `Downloads/Godot_v4.7.2-full`.
- Python 3 disponible como `python`; si no existe, el runner inicia el stub con
  Docker usando la imagen local `thedeathdoku-partidas-service:latest`.
- PowerShell 5.1 o posterior.
- Puerto local disponible. El stub escucha solo en `127.0.0.1`.

## Ejecutar

Desde la carpeta `death-doku`:

```powershell
powershell -ExecutionPolicy Bypass -File tests/run_all.ps1
```

Se puede cambiar el puerto, el límite por proceso y añadir una prueba puntual:

```powershell
powershell -ExecutionPolicy Bypass -File tests/run_all.ps1 -Port 18181 -TimeoutSeconds 120
powershell -ExecutionPolicy Bypass -File tests/run_all.ps1 -AdditionalScript res://tests/mi_prueba.gd
```

El runner importa el proyecto y luego ejecuta cada script de prueba de forma secuencial. Captura stdout y stderr, guarda salidas y logs de Godot en `tests/out/`, y busca `SCRIPT ERROR`, `Invalid assignment`, `Nonexistent function` e `Invalid call` en toda la salida. Cada suite debe imprimir su marcador final `SUITE OK: nombre`; si falta, el runner falla aunque el proceso haya terminado con código cero. El stub se detiene en todos los casos.

El flujo completo de autorización por dispositivo, lectura del perfil y guardado inicial usa HTTP contra el stub local: no abre Keycloak ni utiliza credenciales reales. Las pruebas de biblioteca, detalle y ayudas de casos también usan HTTP contra el stub; sus resúmenes reflejan los cuatro títulos actuales de las semillas, pero no son una lectura en vivo del backend. El detalle 6x8, los retrasos y los errores son respuestas de prueba controladas. Las pruebas de error de autenticación emiten señales públicas de `APIService` con códigos controlados. Las pruebas de diseño de cada estado fuerzan el estado del modal directamente para revisar su visibilidad; el tablero, perfil, catálogo y versus conservan verificaciones con señales simuladas cuando el endpoint correspondiente todavía no está implementado.

## Añadir pruebas por hito

1. Añade un script `verify_<hito>.gd` que extienda `SceneTree` y ejecute sus comprobaciones desde `_initialize()` esperando la rutina asíncrona.
2. Usa `TestSupport.check()` para cada condición y termina con `TestSupport.finish("verify_<hito>")` y `quit(exit_code)`.
3. Para peticiones HTTP, usa `TestSupport.reset()`, `TestSupport.control()` y las fixtures de `stub_http.py`. No agregues tokens reales, secretos ni credenciales.
4. Incorpora el nuevo script a la lista de `scripts` en `run_all.ps1`.
5. Las pruebas del hito de biblioteca deben cubrir lista vacía, datos válidos, filtros, errores, respuestas fuera de orden, navegación y campos opcionales; las del tablero deben cubrir caso vacío, tablero rectangular, pistas y respuestas anulables.
6. `verify_board.gd` cubre el estado de posiciones, tableros 3x3, 9x9 y 6x8, habitaciones, objetos, paredes, interacción por clic y callbacks de arrastre, pistas, ayudas y recursos ausentes. Para añadir cobertura, agrega fixtures al helper `_make_case()` o una función de prueba y mantén cada resultado en una aserción `TestSupport.check()`.

Las pruebas de colocación invocan señales y callbacks de interfaz directamente en headless; esto verifica la lógica de entrada de arrastre y clic, no el gesto físico del ratón. Comprueba ese gesto, el ajuste visual y la legibilidad del zoom manualmente en Godot.

`verify_classic.gd` cubre la creación de una partida CLASSIC, el UUID del intento,
el envío de posiciones y la reutilización del mismo `attemptId` en un reintento.
`verify_timed_versus.gd` comprueba las rutas reales del cliente para partidas
TIMED y VERSUS, el envío de posiciones, progreso y la propagación de errores del
servicio usando únicamente el servidor HTTP local de pruebas.

## Controles negativos

El control de ClassDB crea temporalmente un GDScript con una asignación inválida a `Label.selection_enabled`; `audit_classdb.gd` debe fallar y señalar la propiedad. El control del runner añade temporalmente una suite que imprime `SCRIPT ERROR`; `run_all.ps1` debe devolver un código distinto de cero. Ambos archivos temporales se eliminan después de comprobar el fallo esperado.

Las salidas completas quedan en `tests/out/`, carpeta ignorada por Git. El runner muestra el resultado por script y su duración total.
