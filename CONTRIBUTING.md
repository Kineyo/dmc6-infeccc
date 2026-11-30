# Guía de contribución — DMC6 (Godot 4)

¡Gracias por sumarte al desarrollo de este proyecto fan-made! Sigue estas reglas para mantener el repositorio ordenado:

## Ramas y flujo de trabajo
- No hagas `push` directo a la rama `principal` para cambios grandes o pruebas.
- Crea una rama nueva según lo que vayas a trabajar (por ejemplo: `feat/combate-3d`, `fix/lock-on`, `ui/menu-principal`).

## Estándares de código (Godot 4 / GDScript)
- Escribe los scripts en **GDScript** usando tipado estático siempre que sea posible (`var speed: float = 8.5`, `func _ready() -> void:`).
- Usa `snake_case` para variables y funciones, y `PascalCase` para `class_name` y escenas.
- No subas la carpeta `.godot/` ni archivos de compilación o exportación.

## Antes de abrir un Pull Request (PR)
1. Verifica que el proyecto abra y corra en **Godot 4** sin errores en la consola.
2. Completa la plantilla del PR explicando qué cambiaste y cómo probarlo.
