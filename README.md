<h1 align="center">🕯️ Proyect Mirror</h1>
<p align="center">
  <img src="assets/ui/banner_proyect_mirror.png" alt="Proyect Mirror Banner" width="100%" />
</p>


<p align="center">
  <em>Acción y exploración 3D de terror gótico salomónico en Godot 4.7</em>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Godot-4.7%20Mobile-478CBF?style=for-the-badge&logo=godotengine&logoColor=white" alt="Godot 4.7" />
  <img src="https://img.shields.io/badge/Physics-Jolt%20Physics-1F2937?style=for-the-badge" alt="Jolt Physics" />
  <img src="https://img.shields.io/badge/Estética-Low%20Poly%20PS3-4A2545?style=for-the-badge" alt="Estética Low Poly PS3" />
  <img src="https://img.shields.io/badge/Cámara-3%2F4%20%2B%20Niebla-334155?style=for-the-badge" alt="Cámara 3/4 + Niebla" />
  <img src="https://img.shields.io/badge/Pipeline%203D-Forma%200.4.5-7C2D12?style=for-the-badge" alt="Forma 3D Pipeline" />
  <img src="https://img.shields.io/badge/Licencia-GNU%20GPLv3%20%2B%20Activos%20Reservados-991B1B?style=for-the-badge" alt="Licencia GNU GPLv3 + Activos Reservados" />
</p>

---

## 📖 Sinopsis

**Francisco**, un exorcista atado a una maldición llamada **Yamagh** (su compañero demoníaco espectral), es convocado de urgencia por el convento de un aislado poblado costero. Una fuerza oscura ha envuelto la costa en niebla, dejando a los habitantes a merced de demonios y criaturas grotescas.

A medida que Francisco explore la región junto a Yamagh, descubrirá que detrás de la plaga se esconde una **secta ocultista** liderada por un ex-pastor, cuyo objetivo es invocar una prole demoníaca ligada a los **9 Reyes del Infierno** de la tradición salomónica para someter al mundo.

---

## 🌫️ Estética Low Poly PS3 y Cámara 3/4 + Niebla

- **Dirección artística Low Poly PS3:** Geometría facetada y siluetas marcadas en tonos oscuros de piedra costera, madera envejecida y acentos emisivos ámbar y carmesí para runas, faroles, braseros y portales.
- **Cámara 3/4 elevada (`CameraOrbit3Quarter` en `scripts/camera_orbit.gd`):** Perspectiva en tercera persona en ángulo 3/4 (`pitch_deg = -38.0`, `yaw_deg = 35.0`, rango `[-52.0, -24.0]`, `spring_length = 10.5`, `fov = 48.0`) con amortiguación de seguimiento, rotación orbital opcional con ratón y encuadre asistido al fijar objetivo (`lock_on`).
- **Niebla atmosférica y posprocesado:**
  - [`assets/environments/ps3_town_fog.tres`](assets/environments/ps3_town_fog.tres): niebla exponencial costera gris azulada (`fog_density = 0.028`), `tonemap_mode = 3` (ACES) y *glow* sutil para El Pueblo.
  - [`assets/environments/ps3_salomon_fog.tres`](assets/environments/ps3_salomon_fog.tres): niebla exponencial salomónica en tonos ceniza y carmesí (`fog_density = 0.032`), `tonemap_mode = 3` (ACES) y *glow* intensificado para los dominios demoníacos.
  - [`assets/shaders/ps3_atmosphere.gdshader`](assets/shaders/ps3_atmosphere.gdshader): contraste fílmico, tinte frío en sombras, viñeta radial y grano ligero sobre `GameplayHUD`.

---

## 🗺️ Estructura y Escenarios Jugables

- **El Pueblo — Lobby Principal ([`scenes/levels/town_hub.tscn`](scenes/levels/town_hub.tscn)):** Núcleo central estilo *Majora's Mask* con el Convento (**El Padre**), casas costeras, muelle y faro, **Cartel de Encargos**, **Tienda**, habitantes del poblado y el altar del **Mapamundi**.
- **Diseño de Dominios Salomónicos (Estilo *Super Mario 64*):** Zonas semiabiertas con combate cuerpo a cuerpo, encargos secundarios opcionales, pedestales de *lore* y un portal de regreso al Pueblo tras derrotar al Rey Demonio de cada nivel.
- **Niveles Jugables (1–3) y Mapamundi de los 9 Reyes Salomónicos ([`scripts/game_progression.gd`](scripts/game_progression.gd)):**
  - **Nivel 1 — I. Umbral del Rey Bael** ([`scenes/levels/level_01_bael.tscn`](scenes/levels/level_01_bael.tscn)): primer dominio salomónico regido por **Bael** (*Crónica de Bael y el Ex-Pastor*).
  - **Nivel 2 — II. Dominio de Paimon** ([`scenes/levels/level_02_paimon.tscn`](scenes/levels/level_02_paimon.tscn)): procesión catedralicia en ruinas y arena ritual elevada regida por **Paimon** (*Ecos de la Procesión de Paimon*).
  - **Nivel 3 — III. Bastión de Beleth** ([`scenes/levels/level_03_beleth.tscn`](scenes/levels/level_03_beleth.tscn)): fortaleza salomónica oscura con patio fortificado y estrado de guerra regida por **Beleth** (*El Juramento Roto del Convento*).
  - **Mapamundi completo (Niveles I–IX):** Progresión registrada en `GameProgression` para los **9 Reyes Salomónicos**: *Bael, Paimon, Beleth, Purson, Asmoday, Vine, Balam, Zagan y Belial*.

---

## 👹 Bestiario 3D y Modelos Forma

Todos los personajes, enemigos, jefes y piezas arquitectónicas se modelan de forma procedural con **Forma** (`Z-up`, en metros y apoyados en el suelo) con grupos jerárquicos para animación y colisiones en Godot:

| Categoría | Escena / Recurso | Modelo Forma & GLB |
| --- | --- | --- |
| **Protagonista y Compañero** | [`scenes/player/player.tscn`](scenes/player/player.tscn) | `francisco.forma` / `francisco.glb` · `yamagh.forma` / `yamagh.glb` |
| **NPCs del Pueblo y Dominios** | `town_hub.tscn` · niveles 1–3 | `priest_npc.forma` / `priest_npc.glb` · `villager_npc.forma` / `villager_npc.glb` |
| **Sectario Ocultista** | [`scenes/enemies/cultist_enemy.tscn`](scenes/enemies/cultist_enemy.tscn) | `cultist_enemy.forma` / `cultist_enemy.glb` |
| **Sabueso Grotesco** | [`scenes/enemies/grotesque_hound.tscn`](scenes/enemies/grotesque_hound.tscn) | `grotesque_hound.forma` / `grotesque_hound.glb` |
| **Rey Demonio Bael (Nivel 1)** | [`scenes/enemies/boss_bael.tscn`](scenes/enemies/boss_bael.tscn) | `boss_bael.forma` / `boss_bael.glb` |
| **Rey Demonio Paimon (Nivel 2)** | [`scenes/enemies/boss_paimon.tscn`](scenes/enemies/boss_paimon.tscn) | `boss_paimon.forma` / `boss_paimon.glb` |
| **Rey Demonio Beleth (Nivel 3)** | [`scenes/enemies/boss_beleth.tscn`](scenes/enemies/boss_beleth.tscn) | `boss_beleth.forma` / `boss_beleth.glb` |
| **Arquitectura y Utilería** | `town_hub.tscn` · niveles 1–3 | `convent_church.glb`, `coastal_houses.glb`, `coastal_pier_lighthouse.glb`, `quest_board.glb`, `shop_stall.glb`, `world_map_altar.glb`, `streetlamp.glb`, `town_props.glb`, `solomonic_arch.glb`, `solomonic_pillar.glb`, `brazier.glb`, `return_portal.glb`, `lore_pedestal.glb`, `level_02_cathedral_arena.glb`, `level_03_bastion.glb` |

---

## 🎮 Controles (Input Map)

Definidos exactamente en [`project.godot`](project.godot):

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
| `lock_on` | Clic derecho |
| `interact` | `E` / `F` |
| `yamagh_curse` | `V` / `Q` |

---

## 🧱 Pipeline 3D (`forma`)

Todos los modelos `.glb` nuevos del proyecto se generan y validan a partir de scripts `.forma` bajo `assets/forma/{characters,enemies,environments}/` mediante la herramienta CLI **`forma`** (`forma 0.4.5`):

```bash
forma eval --scene --strict --out assets/models/<categoria>/<nombre>.glb assets/forma/<categoria>/<nombre>.forma
```

- **Estándar de validación:** Geometría cerrada y limpia (`WT=ok`, `NM=0`, `B=0`), caras planas (`flat()`), despliegue UV (`unwrap()`) y jerarquía por nodos (`group(...)`).
- **Pipeline de protagonistas (~10,000 triángulos cada uno):** **Francisco** (`9,852` triángulos en `francisco.glb`) y **Yamagh** (`9,844` triángulos en `yamagh.glb`) siguen un flujo de 4 etapas: *Malla Gris* (`francisco_graymesh.forma`, `yamagh_graymesh.forma`) → *Mapeo UV LSCM* (`unwrap()` con 100 % `TEXCOORD_0`) → *Texturas PNG* en `assets/textures/characters/` → *Materiales `StandardMaterial3D` de Godot 4.7* (`assets/materials/characters/*.tres`) y vinculación PBR en glTF mediante [`tools/bind_character_textures.py`](tools/bind_character_textures.py).
- **Ficha técnica:** Motor **Godot Engine 4.7** (`Mobile`, `Jolt Physics`, `d3d12` en Windows), buses de audio [`default_bus_layout.tres`](default_bus_layout.tres) (`Master`, `Music`, `SFX`), configuración `user://mirror_settings.cfg` y guardado `user://mirror_savegame.dat`.
- **Respaldo Prisma3D:** La carpeta `assets/prisma3d/` conserva los archivos fuente originales de Prisma3D (`.proj`, `.meta`, `.pobject`) con `.gdignore` para que Godot no los importe.

---

## 📁 Estructura del proyecto

```text
.
├── .editorconfig
├── .gitattributes
├── .github/
│   ├── PULL_REQUEST_TEMPLATE.md
│   ├── export_presets.ci.cfg
│   ├── scripts/
│   │   └── validate_repo.py
│   └── workflows/
│       ├── ci.yml
│       └── release.yml
├── .gitignore
├── CONTRIBUTING.md
├── LICENSE
├── README.md
├── default_bus_layout.tres
├── icon.svg
├── project.godot
├── assets/
│   ├── environments/
│   │   ├── ps3_salomon_fog.tres
│   │   └── ps3_town_fog.tres
│   ├── fonts/
│   │   └── BebasNeue-Regular.ttf
│   ├── forma/
│   │   ├── characters/
│   │   │   ├── francisco.forma
│   │   │   ├── francisco_graymesh.forma
│   │   │   ├── priest_npc.forma
│   │   │   ├── villager_npc.forma
│   │   │   ├── yamagh.forma
│   │   │   └── yamagh_graymesh.forma
│   │   ├── enemies/
│   │   │   ├── boss_bael.forma
│   │   │   ├── boss_beleth.forma
│   │   │   ├── boss_paimon.forma
│   │   │   ├── cultist_enemy.forma
│   │   │   └── grotesque_hound.forma
│   │   └── environments/
│   │       ├── coastal_houses.forma
│   │       ├── coastal_pier_lighthouse.forma
│   │       ├── convent_church.forma
│   │       ├── level_02_cathedral_arena.forma
│   │       ├── level_03_bastion.forma
│   │       ├── solomonic_ruins_kit.forma
│   │       └── town_props.forma
│   ├── materials/
│   │   └── characters/
│   │       ├── francisco_coat.tres
│   │       ├── francisco_gear.tres
│   │       ├── francisco_skin.tres
│   │       ├── yamagh_obsidian.tres
│   │       └── yamagh_runes.tres
│   ├── models/
│   │   ├── characters/
│   │   │   ├── francisco.glb
│   │   │   ├── priest_npc.glb
│   │   │   ├── villager_npc.glb
│   │   │   └── yamagh.glb
│   │   ├── enemies/
│   │   │   ├── boss_bael.glb
│   │   │   ├── boss_beleth.glb
│   │   │   ├── boss_paimon.glb
│   │   │   ├── cultist_enemy.glb
│   │   │   └── grotesque_hound.glb
│   │   ├── environments/
│   │   │   ├── brazier.glb
│   │   │   ├── coastal_houses.glb
│   │   │   ├── coastal_pier_lighthouse.glb
│   │   │   ├── convent_church.glb
│   │   │   ├── level_02_cathedral_arena.glb
│   │   │   ├── level_03_bastion.glb
│   │   │   ├── lore_pedestal.glb
│   │   │   ├── quest_board.glb
│   │   │   ├── return_portal.glb
│   │   │   ├── shop_stall.glb
│   │   │   ├── solomonic_arch.glb
│   │   │   ├── solomonic_pillar.glb
│   │   │   ├── streetlamp.glb
│   │   │   ├── town_props.glb
│   │   │   └── world_map_altar.glb
│   ├── prisma3d/
│   │   ├── .gdignore
│   │   └── 59975d9e4ba84cd2a360441c4803a5a7/
│   │       ├── .meta
│   │       ├── project.proj
│   │       └── content/*.pobject
│   ├── shaders/
│   │   └── ps3_atmosphere.gdshader
│   ├── textures/
│   │   └── characters/
│   │       ├── francisco_coat_albedo.png
│   │       ├── francisco_gear_albedo.png
│   │       ├── francisco_skin_albedo.png
│   │       ├── yamagh_obsidian_albedo.png
│   │       └── yamagh_runes_emissive.png
│   └── ui/
│       └── banner_proyect_mirror.png
├── scenes/
│   ├── enemies/
│   │   ├── boss_bael.tscn
│   │   ├── boss_beleth.tscn
│   │   ├── boss_paimon.tscn
│   │   ├── cultist_enemy.tscn
│   │   └── grotesque_hound.tscn
│   ├── levels/
│   │   ├── level_01_bael.tscn
│   │   ├── level_02_paimon.tscn
│   │   ├── level_03_beleth.tscn
│   │   └── town_hub.tscn
│   ├── player/
│   │   └── player.tscn
│   └── ui/
│       ├── gameplay_hud.tscn
│       ├── hub_ui.tscn
│       ├── main_menu.tscn
│       ├── quest_board_ui.tscn
│       ├── shop_ui.tscn
│       └── world_map.tscn
├── scripts/
│   ├── boss_base.gd
│   ├── camera_orbit.gd
│   ├── enemy_base.gd
│   ├── game_progression.gd
│   ├── gameplay_hud.gd
│   ├── hub_ui_controller.gd
│   ├── level_controller.gd
│   ├── mirror_core_system.gd
│   ├── npc_interactable.gd
│   ├── quest_board_ui.gd
│   ├── shop_ui.gd
│   └── world_map.gd
└── tools/
    └── bind_character_textures.py
```

---

## 🧩 Escenas y scripts principales

- [`scenes/ui/main_menu.tscn`](scenes/ui/main_menu.tscn): Menú principal con Nueva Partida, Continuar, Opciones, Créditos y carga asíncrona hacia El Pueblo.
- [`scenes/levels/town_hub.tscn`](scenes/levels/town_hub.tscn): **El Pueblo (Lobby Principal)** con el Convento (**El Padre**), **Cartel de Encargos**, **Tienda**, altar del **Mapamundi** y habitantes.
- [`scenes/levels/level_01_bael.tscn`](scenes/levels/level_01_bael.tscn), [`level_02_paimon.tscn`](scenes/levels/level_02_paimon.tscn) y [`level_03_beleth.tscn`](scenes/levels/level_03_beleth.tscn): Los tres dominios salomónicos jugables con enemigos comunes, encargos secundarios, pedestales de *lore*, jefes Reyes Demonio y portal de regreso.
- [`scenes/player/player.tscn`](scenes/player/player.tscn) & [`scripts/mirror_core_system.gd`](scripts/mirror_core_system.gd): Control de **Francisco** (`CharacterBody3D`), cámara 3/4 (`CameraOrbit3Quarter`), doble salto, esquiva con invulnerabilidad, combo cuerpo a cuerpo, fijado de objetivo y maldición/órbita de **Yamagh**.
- [`scripts/enemy_base.gd`](scripts/enemy_base.gd) & [`scripts/boss_base.gd`](scripts/boss_base.gd): IA de enemigos y jefes salomónicos con patrulla, persecución, telegrafiado de ataque, retroceso por impacto y barra de vida de jefe en [`scenes/ui/gameplay_hud.tscn`](scenes/ui/gameplay_hud.tscn).
- [`scripts/game_progression.gd`](scripts/game_progression.gd): Autoload `GameProgression` con los **9 niveles salomónicos**, fragmentos de *lore*, monedas, tienda, encargos y guardado en `user://mirror_savegame.dat`.

---

## 🚀 Cómo abrir y probar

1. Abre **Godot Engine 4.7** (o superior compatible con la rama 4.7).
2. Haz clic en **Importar** y selecciona [`project.godot`](project.godot) en la raíz del repositorio.
3. Al abrirlo por primera vez, Godot generará `.godot/` e importará los modelos `.glb`, fuentes y recursos de entorno/shader.
4. Pulsa **F5** para iniciar el juego desde [`scenes/ui/main_menu.tscn`](scenes/ui/main_menu.tscn).
5. La configuración de usuario y las partidas se guardan en `user://mirror_settings.cfg` y `user://mirror_savegame.dat` (buses `Master`, `Music` y `SFX` en [`default_bus_layout.tres`](default_bus_layout.tres)).

---

## ⚙️ CI y Releases Multiplataforma (GitHub Actions)

- **CI ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)):** Ejecuta en cada `push`/`PR` la auditoría estática ([`.github/scripts/validate_repo.py`](.github/scripts/validate_repo.py)) y la validación headless en **Godot 4.7** (`--import` + `--check-only` en todos los scripts).
- **Release Multiplataforma ([`.github/workflows/release.yml`](.github/workflows/release.yml)):** Compila y empaqueta **Windows PC** (`.zip`), **Linux PC** (`.tar.gz`) y **Android Móvil** (`.apk`) usando [`.github/export_presets.ci.cfg`](.github/export_presets.ci.cfg), genera `SHA256SUMS.txt` y publica la release en **GitHub Releases**:

```bash
git tag -a v0.1.0 -m "Release v0.1.0: Proyect Mirror (Windows, Linux, Android)"
git push origin v0.1.0
```

---

## ⚖️ Licencia

El código base abierto de este repositorio se distribuye bajo **GNU General Public License v3.0 (GPLv3)** ([`LICENSE`](LICENSE)). Los activos originales, personajes (**Francisco**, **Yamagh**, **El Padre**, los **9 Reyes Salomónicos**), modelos 3D, escenas y lógica específica del proyecto permanecen reservados bajo **Todos los Derechos Reservados**.
