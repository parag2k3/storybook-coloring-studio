# Storybook Coloring Studio

A **Playful Toybox / Storybook** Godot 4 drawing and coloring app designed for toddlers ages **2–4** (targeted at Samsung Galaxy Tab S5e `2560×1600` landscape, 100% offline-ready).

## Features
- **Dynamic Bottom Color Tray:** 12 toddler-friendly colors rendered as the currently active coloring instrument (**Crayon**, **Marker**, **Paintbrush**, or **Paint Bucket**) with bounce animations and C Major Pentatonic notes.
- **Left Tool Dock:** Crayon, Marker, Paintbrush, Paint Bucket (tap-to-fill closed regions), Eraser (never erases outlines), and a **Size Selector** (3 chunky visual sizes by default, or switchable to a **Sliding Scale** in the Parent Menu).
- **Always-Visible Coloring Pages:** 2-layer compositing keeps crisp, thick black outlines locked above the paint layer across **20 pages** (Blank Paper + Animals, Vehicles, Outside, Home & School, Underwater, and Space).
- **Stay-in-the-Lines Assist:** Optional parent toggle using a precomputed region ID map so little fingers stay neatly inside shapes.
- **Undo / Redo & Safe Clear:** 20-step history stack including an undoable Clear Canvas button.
- **Unified Playful Toybox Theme & Parent Gate:** Soft pastel storybook frames, wooden stamp badges, auto-fading splash card, 3.0-second press-and-hold (or two-finger downward drag) Parent Menu with **Save Drawing to Photos / Gallery**, plus automatic background auto-save.

## Verification & Asset Generation

```bash
# Regenerate all 19 thick-outline transparent coloring pages + manifest.json
python3 tools/generate_coloring_pages.py

# Static script check (zero parser errors)
godot --headless --path . --check-only --quit

# Run automated headless verification suite
godot --headless --path . --script res://tests/run_tests.gd
```
