# Manual Icon Design Folder

Edit any PNG file here in your preferred image editor (Figma, Photoshop, Paint.NET, GIMP, Aseprite, etc.), then rebuild all skins and preview images.

## Folder Layout & Canvas Sizes

| Folder | Control | Canvas Size |
|---|---|---|
| `avro-icon/` | Avro logo button | `30 × 28` px |
| `keyboard-mode/english/` | English mode pill | `52 × 18` px |
| `keyboard-mode/bangla/` | বাংলা mode pill | `52 × 18` px |
| `keyboard-layout/` | Layout dropdown bar (under mode pill) | `52 × 9` px |
| `layout-viewer/` | Layout viewer button | `30 × 28` px |
| `avro-mouse/` | Avro Mouse button | `30 × 28` px |
| `tools/` | Tools / settings button | `30 × 28` px |
| `exit/` | Exit button | `30 × 28` px |

Each folder supports three states:
- `normal.png` — default starter icon (pre-populated with the current transparent PNG icon)
- `over.png` — optional hover state override (leave empty to automatically reuse `normal.png`)
- `down.png` — optional pressed state override (leave empty to automatically reuse `normal.png`)

## How Custom PNGs Are Rendered

- **Monochrome / single-color PNGs on a transparent background** (recommended): The build script automatically tints your icon to match each theme's foreground color (`Fg`, `OverFg`, `DownFg`) and places it on the theme's pill background.
- **Multi-color PNGs on a transparent background**: Composited onto each theme's pill background while preserving your custom colors.
- **High-resolution PNGs** (e.g., `60 × 56` or `120 × 112` for `30 × 28`): Automatically downscaled cleanly to the button size while preserving aspect ratio.
- **Deleting or emptying `normal.png`**: Falls back to the built-in generator in `scripts/build-skins.ps1`.

## Rebuild After Editing

```powershell
.\scripts\build-skins.ps1
.\scripts\update-previews.ps1
```

To reset all `normal.png` starter files back to the built-in icons:

```powershell
.\scripts\build-skins.ps1 -ExportIcons
```
