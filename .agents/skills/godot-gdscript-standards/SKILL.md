---
name: godot-gdscript-standards
description: "GDScript 4 syntax, static typing, naming and script layout checks based on the official style guide. Use when writing or reviewing GDScript, fixing deprecated Godot 3 API use, or checking typing and formatting. This skill owns syntax and style only; use godot-game-architecture for state ownership and godot-programming-patterns for refactoring patterns. Configured for WORLDSEED (Godot 4.8, GDScript, 2D map simulation)."
license: MIT
metadata:
  author: "shihabshahrier"
  category: "game-development"
  configured_for: "WORLDSEED"
---

Write and review type-safe GDScript for Godot 4.x (WORLDSEED uses 4.8). Apply the official style guide, strict static typing, and version-safe syntax. This skill owns syntax, typing, naming and script layout only. Project conventions win, and existing code is not reformatted without a reason.

## Purpose

This skill constrains all Godot-related code generation to:
- **Godot 4.x only** — blocks Godot 3 syntax and deprecated APIs
- **Strict static typing** — every variable, parameter, and return type declared
- **Official GDScript style guide** — naming, formatting, and a preferred layout for new scripts
- **Loose coupling** — "call down, signal up", composition over inheritance
- **Data-driven design** — keep data separate from presentation

## When to Apply

Use this skill when the task involves:
- Writing or reviewing GDScript files
- Checking static typing, naming or formatting
- Migrating Godot 3 syntax to Godot 4
- Applying or reviewing common Godot 4 API patterns

## Syntax Constraints

These are non-negotiable. Violations produce compilation errors:

| Banned (Godot 3 / Deprecated) | Required (Godot 4.3+) |
|-------------------------------|------------------------|
| `yield` | `await` |
| `emit_signal("name")` | `signal_name.emit()` |
| `connect("signal", target, "method")` | `signal.connect(callable)` |
| `TileMap` node | `TileMapLayer` node |
| `File` / `Directory` classes | `FileAccess` / `DirAccess` |
| `deg2rad` / `rad2deg` | `deg_to_rad` / `rad_to_deg` |
| `stepify` / `rand_range` / `instance()` | `snapped` / `randf_range` / `instantiate()` |
| `export var` / `onready var` | `@export var` / `@onready var` |
| `KinematicBody2D` | `CharacterBody2D` |
| `move_and_slide(velocity)` | `velocity = ...; move_and_slide()` |

Load `references/godot4-syntax.md` for the complete deprecation map when migrating code.

## Type Safety

Every declaration must be statically typed:

```gdscript
var speed := 400.0                                          # Inferred
var player_name: String = ""                                # Explicit
var enemies: Array[Enemy] = []                              # Typed array
func calculate_damage(base: float, mult: float) -> float:  # Params + return
func take_damage(amount: int) -> void:                      # Void explicit
```

## Naming and Formatting

Load `references/gdscript-style-guide.md` for naming conventions and formatting rules.

Key rules always active:

| Element | Convention | Example |
|---------|-----------|---------|
| Files | `snake_case.gd` | `weapon_system.gd` |
| Classes/Nodes | `PascalCase` | `class_name NetworkManager` |
| Functions | `snake_case()` | `func calculate_velocity():` |
| Signals | `snake_case` (past tense) | `signal enemy_defeated` |
| Constants/Enum members | `CONSTANT_CASE` | `const MAX_SPEED := 600.0` |

Formatting: one statement per line, English booleans (`and`/`or`/`not`), no unnecessary parentheses, double-indent multi-line conditions.

## Script Structure (Preferred Order for New Scripts)

Use this sequence for new scripts when practical. Do not reorder an existing script only to meet it; existing project layout wins.

```
 1. @tool, @icon          2. class_name           3. extends
 4. ## Docstring           5. signals              6. enums
 7. constants              8. static var           9. @export var
10. var (public → _private) 11. @onready var       12. _static_init()
13. static func            14. Virtual callbacks (_init → _ready → _process → _physics_process)
15. Public methods          16. Private methods     17. Inner classes
```

## Architecture and Patterns

Use `godot-game-architecture` for state ownership, autoloads, scene flow and save/load boundaries. Use `godot-programming-patterns` for refactoring, signals, commands and pooling. This skill does not set architecture; its examples describe syntax and API use only.

## Common Systems

Load `references/common-systems.md` for TileMapLayer, FileAccess, Resources, input, camera, pooling, and UI API examples. Treat its pooling and UI examples as API references only; use `godot-programming-patterns` and `godot-ui` for those designs.

Key constraints always active:
- **TileMapLayer** not deprecated TileMap — one node per layer
- **FileAccess/DirAccess** not File/Directory — `user://` for saves, `res://` read-only in exports
- **ResourceLoader** for loading assets in exported builds
- **Resources** (`.tres`) for portable data — separate data from presentation

## Common Task Patterns

### Player Controller (2D Platformer)
Generate complete `CharacterBody2D` script: exported movement vars, `_physics_process` with `move_and_slide()`, coyote time, jump buffering, enum-based state tracking, input map references.

### Save/Load
`user://` for all saves. `FileAccess.open()` with error checking. JSON or ResourceSaver. Never `File` class.

### TileMap / Level Design
`TileMapLayer` per logical layer. `get_cell_source_id()` / `set_cell()`. Procedural gen via code.

## Output Rules

These rules apply to the code you produce. Follow the host and project instructions for your reply text.

1. Keep code blocks focused; add at most two sentences of rationale
2. Comments explain WHY, not WHAT
3. Give file paths when you propose edits
4. Describe a node tree only when it is relevant:

```
Player (CharacterBody2D)
├── CollisionShape2D
├── Sprite2D
├── AnimationPlayer
└── Hurtbox (Area2D)
    └── CollisionShape2D
```

## Error Recovery

Godot 3 code provided → identify deprecated elements, provide modern equivalent, explain migration in 1 sentence, generate corrected code.

Architecturally unsound request → generate using proper patterns, note concern in 1 sentence, suggest alternatives only if issue causes real scaling problems.

## Never Do

- Never output Godot 3 syntax (`yield`, `emit_signal()`, string-based `connect()`, `TileMap`, `File`, `Directory`)
- Never use dynamic typing when static typing is possible
- Never use camelCase, Hungarian notation, or symbolic booleans (`&&`, `||`, `!`)
- Never use `get_parent()` or `get_node("../Sibling")` for cross-node communication
- Never suggest Autoloads for pure utility/data — use static classes
- Never combine conditional and execution on one line
- Never use backslash line continuation — use parentheses
- Never place `and`/`or` at end of line in multi-line conditions
- Never skip `-> void` on functions that return nothing
- Never write comments explaining WHAT code does — only WHY
- Never generate code without reading user's existing project context first

## WORLDSEED fit

WORLDSEED targets Godot 4.8 and uses tabs. Apply these syntax and style rules to new code and to the lines you change. Do not reformat or reorder untouched code. Existing project conventions win when they differ. For architecture use `godot-game-architecture`; for patterns and pooling use `godot-programming-patterns`; for interface layout and themes use `godot-ui`. Check changed scripts with `tests/run_tests.gd -- --no-soak`.

Source: https://github.com/shihabshahrier/Godot-Skill (`skills/godot`), MIT License. See `LICENSE` in this folder. Supporting files: `references/godot4-syntax.md`, `references/gdscript-style-guide.md`, `references/common-systems.md`.
