# Godot Web Game Project Rules

## Engine & Renderer
- **Engine:** Godot 4.8 Stable (GDScript only)
- **Renderer:** Compatibility (WebGL / GLES3)
- **Target:** Web export (Single-Threaded, `use_threads=false`), under 50 MB total build size
- **Textures:** Desktop + Mobile VRAM compression (`Import ETC2 ASTC` enabled)

## 3D Asset Pipeline
- **Blender Path:** `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`
- Generate low-poly `.glb` models via headless Blender 5.3 Python (`bpy`) scripts and export directly into `res://assets/models/`.
- Keep polygon counts and texture sizes lightweight for fast browser loading.

## CrazyGames SDK
- Installed and enabled at `res://addons/crazygames`.
- Call `CrazyGames` gameplay start/stop and ad hooks at natural menu/round transitions.
- Always guard SDK calls so the game runs cleanly in local desktop testing without crashing.

## Code & Workflow Standards
- Keep scenes modular and decoupled.
- Write headless GDScript tests for core gameplay loops before handoff.
- Do not modify `export_presets.cfg` or `addons/crazygames` unless explicitly asked.
