<p align="center">
  <img src="App/icon_edrive_lab.png" alt="Edrive-Lab Icon" width="128" />
</p>

<h1 align="center">Edrive-Lab</h1>

<p align="center">
  <strong>Simulación Automotriz 2D para la Enseñanza de Machine Learning</strong><br/>
  Laboratorio interactivo de neuroevolución desarrollado 100% en GDScript sobre Godot Engine 4.8.
</p>

---

## Acerca del proyecto

**Edrive-Lab** es una herramienta educativa interactiva diseñada para visualizar cómo una red neuronal aprende a conducir vehículos autónomos mediante algoritmos genéticos (prueba y error), sin necesidad de programar reglas de conducción a mano.

El usuario puede diseñar circuitos en una cuadrícula, configurar parámetros físicos de los vehículos, observar en tiempo real los sensores `RayCast2D` y las activaciones de la red neuronal, y poner a competir distintos niveles de IA entrenados.

---

## Características principales

* **Editor de circuitos en cuadrícula:** dibujo interactivo con grosores de `1x1` a `7x7` celdas, deshacer/rehacer, galería de 50 presets, validación topológica automática, guardado/carga en `user://` y generación de *checkpoints* en sentido horario.
* **50 presets de mapas variados:** pistas que cubren rectas, curvas cerradas, horquillas y lazos peninsulares (`Assets/Presets_mapas/mapa_01.tres` a `mapa_50.tres`).
* **50 presets de vehículos:** perfiles físicos cuantizados en `[0.00, 1.00]` (`velocidad_maxima`, `aceleracion`, `frenado`, `control`, `agarre`), desde configuraciones extremas hasta balanceadas (`Assets/Presets_vehiculos/vehiculo_01.tres` a `vehiculo_50.tres`).
* **10 niveles progresivos de IA:** cerebros entrenados desde novato hasta experto (`Assets/Presets_ia/nivel_01.tres` a `nivel_10.tres`).
* **Modo carrera completo y audio procedural:** carreras multiagente (o jugador humano vs. IA), pausa local, selector de vueltas, podio con resumen de carrera, audio procedural sintetizado (`GestorAudio`), control de velocidad (`1x`, `2x`, `4x`) y preferencias persistentes en `user://config_usuario.cfg`.
* **Explicabilidad interactiva (XAI):** visor de red neuronal en tiempo real con ablación de entradas/neuronas ocultas, inyección de ruido sensorial, avance paso a paso (`+1 tick`) y 4 modos de coloración en la estela telemétrica.
* **Laboratorio ML interactivo (Estudio ML):** 4 pestañas educativas: entrenamiento genético en vivo (15–30 agentes, exportación de cerebros `.tres` y reportes CSV/JSON de fitness en `user://reportes_ml/`), Matriz de Generalización `5×4` + Demo de Overfitting (con exportación CSV/JSON), Histograma de 170 genes + comparativa Humano vs. IA, y 3 Retos Guiados verificables.
* **Glosario ML contextual:** guía interactiva accesible desde todas las vistas del programa.
* **Motor de entrenamiento masivo por consola:** evaluación y evolución paralela multi-proceso (`EntrenadorMasivo.gd`) sobre la matriz completa de `2,512` escenarios (`50 mapas × 50 vehículos + 12 combinaciones oficiales`).

---

## Arquitectura de la IA

* **Topología fija `18 -> 8 -> 2`** con activación `tanh()` (**170 parámetros/genes** acotados en `[-10.0, 10.0]`):
  * **18 entradas:** `14` sensores `RayCast2D` (`11` frontales + `3` traseros), `2` señales de brújula hacia el siguiente *checkpoint* y `2` señales de estado/memoria.
  * **8 neuronas ocultas.**
  * **2 salidas directas:** aceleración (incluyendo reversa) y giro en `[-1.0, 1.0]`.
* **Control puro sin heurísticas:** `VehiculoAgente` delega el 100% de las decisiones de movimiento a las salidas de `RedNeuronal`, sin reglas o ayudas hardcodeadas.

---

## Resultados del entrenamiento final

* **Evaluación canónica de `nivel_10.tres` (`EntrenadorMasivo --evaluar --canonico --nivel=10 --workers=10`):**
  * **`2,406 / 2,512` escenarios completados (`95.78%`)**
  * **`2,394 / 2,500` presets (`95.76%`)** + **`12 / 12` pistas oficiales (`100%`)**
  * **Velocidad promedio en Óvalo Clásico:** `96.7 px/s`
* **Progresión curricular `N1..N10` (sobre 62 combinaciones estratificadas):**
  * Completados: `[0, 6, 13, 16, 25, 34, 43, 48, 53, 57]`

---

## Requisitos y ejecución

* **Motor:** Godot Engine `4.8` (renderizador *GL Compatibility*)
* **Sistema operativo:** Windows 10 / 11
* **Hardware recomendado:** procesador multinúcleo (ej. Intel Core i5 12.ª gen.), 8 GB de RAM, GPU compatible con OpenGL/Vulkan.

### Abrir el proyecto en Godot

1. Clona el repositorio y abre `project.godot` desde **Godot Engine 4.8**.
2. Ejecuta la escena principal (`res://Assets/Escenas/Vistas/menu_principal.tscn`).

### Comandos útiles por consola (*headless*)

Evaluar `nivel_10.tres` en modo canónico sobre la matriz completa usando 10 workers:

```powershell
godot --headless --path . -s res://Assets/Scripts/Ia/EntrenadorMasivo.gd -- --evaluar --canonico --nivel=10 --workers=10
```

Ejecutar pruebas unitarias y suite E2E:

```powershell
godot --headless --path . -s res://tests/test_fase1_agente.gd
godot --headless --path . -s res://tests/test_fase2_ia.gd
godot --headless --path . -s res://tests/test_fase3_vista3.gd
godot --headless --path . -s res://tests/test_fase4_carrera.gd
godot --headless --path . -s res://tests/test_presets_mapas.gd
godot --headless --path . -s res://tests/test_presets_vehiculos.gd
godot --headless --path . -s res://tests/benchmark_presets_ia.gd
godot --headless --path . -s res://tests/test_entrenamiento_masivo.gd
godot --headless --path . -s res://tests/test_nuevas_funcionalidades.gd
godot --headless --path . -s res://tests/e2e/run_e2e.gd
```

---

## Estructura del repositorio

```text
Edrive-Lab/
├── App/                      # Recursos de aplicación e icono oficial
├── Assets/
│   ├── Escenas/              # Vistas principales (incluye Laboratorio ML) y componentes
│   ├── Presets_ia/           # Cerebros entrenados nivel_01.tres .. nivel_10.tres
│   ├── Presets_mapas/        # 50 mapas variados (mapa_01.tres .. mapa_50.tres)
│   ├── Presets_vehiculos/    # 50 perfiles de vehículos (vehiculo_01.tres .. vehiculo_50.tres)
│   ├── Scripts/
│   │   ├── Agente/           # Física del vehículo y estela telemétrica (4 modos)
│   │   ├── Educacion/        # Gráfica fitness, histograma, generalización, retos y glosario
│   │   ├── Ia/               # Red neuronal, algoritmo genético y entrenador masivo
│   │   ├── Pistas/           # Editor, arquetipos, presets, constructor y checkpoints
│   │   ├── UI/               # BotonAnimado y VisorRedNeuronal (XAI)
│   │   ├── Vehiculos/        # Presets físicos de vehículos
│   │   ├── Vistas/           # Controladores de escenas principales y Laboratorio ML
│   │   ├── datos_simulacion.gd  # Autoload de estado global y preferencias en user://
│   │   └── gestor_audio.gd      # Sintetizador de audio procedural en GDScript
│   ├── Sprites/              # Sprites y tileset de pista
│   └── Temas/                # Tema visual de interfaz (tema_telemetria.tres)
├── tests/                    # Suites unitarias, benchmark y E2E (Tiers 1-4)
├── export_presets.cfg        # Configuración de exportación Windows Desktop
├── project.godot             # Configuración del proyecto Godot 4
└── LICENSE                   # Licencia MIT
```

---

## Autores

Proyecto desarrollado para la asignatura de **Sistemas Inteligentes** (Ingeniería en Software — **UAdeO**):

* Daniel Valenzuela Orrantia
* Vidal Fernando Verdugo Arredondo
* Jose Eduardo Garcia Garcia

## Licencia

Distribuido bajo la licencia **MIT**. Consulta el archivo [LICENSE](LICENSE) para más información.
