# Guía de contribución — Proyect Mirror (Godot 4)

¡Gracias por sumarte al desarrollo de **Proyect Mirror**! Sigue estas reglas para mantener el repositorio ordenado:

## Ramas y flujo de trabajo
- No hagas `push` directo a la rama `principal` para cambios grandes o pruebas.
- Crea una rama nueva según lo que vayas a trabajar (por ejemplo: `feat/combate-yamagh`, `feat/pueblo-convento`, `fix/lock-on`, `ui/mapamundi`).

## Estándares de código (Godot 4 / GDScript)
- Escribe los scripts en **GDScript** usando tipado estático siempre que sea posible (`var speed: float = 8.5`, `func _ready() -> void:`).
- Usa `snake_case` para variables y funciones, y `PascalCase` para `class_name` y escenas.
- Mantén la estética **Low Poly PS3** y no subas la carpeta `.godot/` ni archivos de compilación o exportación.

## Antes de abrir un Pull Request (PR)
1. Verifica que el proyecto abra y corra en **Godot 4.7** sin errores en la consola.
2. Completa la plantilla del PR explicando qué cambiaste y cómo probarlo.
