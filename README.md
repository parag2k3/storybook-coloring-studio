# Storybook Coloring Studio

A tactile, **Playful Toybox / Storybook** drawing and coloring studio built with **Godot 4** for toddlers ages **2–4** (designed for landscape Android tablets like the Samsung Galaxy Tab S5e `2560×1600`, 100% offline with zero ads, zero tracking, and zero internet permissions).

## Features

- **Instrument-Shaped Bottom Color Tray:** 12 bold, kid-friendly colors rendered directly as the active coloring instrument (**Crayon**, **Marker**, **Paintbrush**, or **Paint Bucket**). Picking a color pops it upward with a gentle C Major Pentatonic marimba note.
- **Toddler-Friendly Tool Dock:**
  - **Crayon** — waxy paper-grain texture
  - **Marker** — bold, crisp solid strokes
  - **Paintbrush** — soft feathered painterly strokes
  - **Paint Bucket** — tap-to-fill closed shapes with zero white halo gaps
  - **Eraser** — erases paint back to warm paper without ever harming coloring page outlines
  - **Size Selector** — defaults to **3 chunky visual dots** (Small / Medium / Big), switchable to a **continuous sliding scale** in the Parent Menu
- **Always-Visible Coloring Pages (20 Pages Offline):**
  - 2-layer compositing keeps crisp, thick black outlines locked above the paint layer at all times.
  - Visual-only thumbnail picker with wooden stamp category badges across **Blank Paper**, **Animals** (4), **Vehicles** (3), **Outside** (3), **Home & School** (3), **Underwater** (3), and **Space** (3).
- **Stay-in-the-Lines Assist:** Optional Parent Menu toggle powered by a precomputed region map so young toddlers can scribble freely while staying neatly inside shapes.
- **Zero-Frustration Controls:**
  - 20-step **Undo / Redo** stack, including an **undoable Clear Canvas** button so accidental taps are always one tap away from recovery.
  - Up to **5 simultaneous touch points** with `48 px` edge palm rejection and `>= 120×120 px` hit targets.
  - Automatic background **auto-save** (`user://autosave.png`).
- **Unified Playful Toybox Theme & Parent Gate:**
  - Soft pastel storybook frames, warm birch wood trim, matching wooden stamp badges, and an auto-fading splash card.
  - **Grown-Ups Menu** protected by a **3.0-second continuous press-and-hold** corner lock (or two-finger simultaneous downward drag) with **Save Drawing to Photos / Gallery** PNG export.

## Download & Install (Android)

Download the latest signed APK from the [GitHub Releases](https://github.com/parag2k3/storybook-coloring-studio/releases) page and sideload it onto your Android tablet (e.g., Galaxy Tab S5e, Android 9+).

## Development & Verification

```bash
# Regenerate all 19 thick-outline transparent coloring pages + manifest.json
python3 tools/generate_coloring_pages.py

# Static GDScript check (zero parser errors)
godot --headless --path . --check-only --quit

# Run the automated headless verification suite
godot --headless --path . --script res://tests/run_tests.gd

# Export Android APK (requires Godot 4.3 Android export templates + Android SDK)
godot --headless --path . --export-debug "Android" build/storybook-coloring-studio.apk
```

## License

This project is licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see the [LICENSE](LICENSE) file for details.
