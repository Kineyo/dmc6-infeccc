# DMC6 — La Casa de los Locos (`dmc6-infeccc`)

Proyecto de juego de acción 3D en **Godot 4.6** (renderizado `Mobile` y física `Jolt Physics`).

## Estructura del proyecto

```text
dmc6-infeccc/
├── .editorconfig
├── .gitattributes
├── .gitignore
├── README.md
├── default_bus_layout.tres
├── icon.svg
├── icon.svg.import
├── project.godot
├── assets/
│   ├── fonts/
│   │   └── BebasNeue-Regular.ttf
│   ├── models/
│   │   └── escenario_nivel1.glb
│   └── prisma3d/
│       ├── .gdignore
│       └── 59975d9e4ba84cd2a360441c4803a5a7/
│           ├── .meta
│           ├── project.proj
│           └── content/*.pobject
├── scenes/
│   ├── node_3d.tscn
│   ├── levels/
│   │   └── mission_01.tscn
│   ├── player/
│   │   └── player.tscn
│   └── ui/
│       └── main_menu.tscn
└── scripts/
    ├── camera_orbit.gd
    ├── dmc6_core_system.gd
    ├── node_3d.gd
    └── node_3d.gd.uid
```

> **Nota:** La carpeta `assets/prisma3d/` conserva los archivos fuente originales de Prisma3D (`.proj`, `.meta` y `.pobject`) e incluye un archivo `.gdignore` para que Godot no intente importarlos como recursos mientras Git los mantiene respaldados.

## Escenas y scripts principales

- [`scenes/ui/main_menu.tscn`](scenes/ui/main_menu.tscn): escena principal configurada en [`project.godot`](project.godot). Incluye menú principal, opciones (volúmenes `Master`, `Music`, `SFX`, pantalla completa y V-Sync), créditos y pantalla de carga asíncrona.
- [`scenes/player/player.tscn`](scenes/player/player.tscn): escena base del jugador (`CharacterBody3D`) con `CoreSystem`, `VisualMesh` (`WeaponHitbox`) y `CameraPivot` (`SpringArm3D` + `Camera3D`).
- [`scenes/levels/mission_01.tscn`](scenes/levels/mission_01.tscn): primer nivel jugable con `escenario_nivel1.glb`, suelo de colisión, iluminación, instancia de `Player` y un `TrainingDummy` en el grupo `"enemies"` para probar el combate y el `lock_on`.
- [`scripts/dmc6_core_system.gd`](scripts/dmc6_core_system.gd): clase `DMC6CoreSystem` (`extends Node`) con modos `MAIN_MENU` y `GAMEPLAY`, carga asíncrona de escenas, persistencia en `user://dmc6_settings.cfg`, movimiento 3D relativo a cámara, salto/doble salto, esquiva con invulnerabilidad, combo cuerpo a cuerpo de 4 golpes, fijado de objetivo y señal `devil_trigger_toggled`.
- [`scripts/camera_orbit.gd`](scripts/camera_orbit.gd): órbita de cámara con ratón para `CameraPivot` (captura el cursor al iniciar y alterna con `Esc` o clic izquierdo).

## Controles configurados (Input Map)

Definidos en [`project.godot`](project.godot):

| Acción | Teclado / Ratón |
| --- | --- |
| `move_forward` | `W` / Flecha arriba |
| `move_backward` | `S` / Flecha abajo |
| `move_left` | `A` / Flecha izquierda |
| `move_right` | `D` / Flecha derecha |
| `sprint` | `Shift` |
| `jump` | `Espacio` |
| `dodge` | `Ctrl` / `K` |
| `attack_melee` | Clic izquierdo / `J` |
| `lock_on` | Clic derecho / `E` |
| `devil_trigger` | `V` / `Q` |

## Audio y configuración en Godot

- **Motor**: Godot **4.6** (`Mobile`, `Jolt Physics`, `d3d12` en Windows).
- **Buses de audio** ([`default_bus_layout.tres`](default_bus_layout.tres)): `Master`, `Music` y `SFX`.
- **Archivo de configuración de usuario**: `user://dmc6_settings.cfg`.
- **Archivo de guardado esperado por "Continuar"**: `user://dmc6_savegame.dat`.

## Cómo abrir el proyecto

1. Abre **Godot 4.6** (o superior compatible con la rama 4.6).
2. Haz clic en **Importar** y selecciona [`project.godot`](project.godot) en la raíz del repositorio.
3. Al abrirlo por primera vez, Godot generará `.godot/` y los archivos `.import` para `assets/models/escenario_nivel1.glb` y `assets/fonts/BebasNeue-Regular.ttf`.
4. Pulsa **F5** para iniciar desde [`scenes/ui/main_menu.tscn`](scenes/ui/main_menu.tscn).
