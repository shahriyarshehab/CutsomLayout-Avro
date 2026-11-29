# Avro Customization

Custom **skins**, **keyboard layouts**, **manual icon overrides**, and **PowerShell build scripts** for [Avro Keyboard](https://www.omicronlab.com/avro-keyboard.html) (v5) on Windows.

---

## Table of Contents

- [Skins](#skins)
- [Keyboard Layouts](#keyboard-layouts)
- [Installation](#installation)
- [Toolbar Architecture](#toolbar-architecture)
- [Customizing Icons & Themes](#customizing-icons--themes)
- [Project Structure](#project-structure)
- [Credits](#credits)

---

## Skins

All skins share a compact `234 × 36` px toolbar layout with 7 active controls (`AvroIcon`, `KeyboardMode`, `KeyboardLayout`, `LayoutViewer`, `AvroMouse`, `Tools`, `Exit`), grouped by two vertical dividers (`Web` and `Help` are hidden).

### Obsidian (`v2.0`)

Carbon-black technical toolbar (`#0D1117`) inspired by Obsidian dark mode, featuring sharp `3px` pill geometry, a cyan top-edge glow (`#1F636B`), left-striped mode pills, segmented dividers, electric cyan controls (`#39C5CF` / `#56D4DD`), and a crimson exit cue (`#F85149`).

![Obsidian skin preview](previews/obsidian.png)

- **Download:** [Obsidian.avroskin](./Obsidian.avroskin)

### Marshmallow White (`v2.0`)

Soft pillowy cream toolbar (`#FAF4ED`) built on a Rosé Pine Dawn palette, pairing extra-rounded `7px` pills, dotted dividers, a warm rose Avro emblem (`#B4637A`), pastel indicator dots, and a muted pine Bangla badge (`#286983`).

![Marshmallow White skin preview](previews/marshmallow-white.png)

- **Download:** [Marshmallow White.avroskin](<./Marshmallow White.avroskin>)

### Rose Pine Mini Tune (`v3.0`)

Deep dusk-violet Rosé Pine toolbar (`#1F1D2E`) with `5px` pills, solid accented dividers, a warm gold Avro emblem (`#F6C177`), iris controls (`#C4A7E7`), underline-accented mode pills, a foam-cyan Bangla badge (`#9CCFD8`), and rose-love exit feedback (`#EB6F92`).

![Rose Pine Mini Tune skin preview](previews/rose-pine-mini.png)

- **Download:** [Rose Pine Mini.avroskin](<./Rose Pine Mini.avroskin>)

### Rose Pine Moon (`v2.0`)

Serene twilight-indigo Rosé Pine Moon toolbar (`#232136`) with `6px` borderless elevated mode pills, tapered dividers, moonlight-silver icons (`#E0DEF4`), rose Avro & exit accents (`#EA9A97`), and a cool foam Bangla mode pill (`#9CCFD8`).

![Rose Pine Moon skin preview](previews/rose-pine-moon.png)

- **Download:** [Rose Pine Moon.avroskin](<./Rose Pine Moon.avroskin>)

---

## Keyboard Layouts

Included `.avrolayout` files for Avro Keyboard v5:

| File | Layout Name | Version | Developer | Notes |
|---|---|---|---|---|
| [Bijoy Layout For Avro Keyboard.avrolayout](<./Bijoy Layout For Avro Keyboard.avrolayout>) | `Uni-Bijoy` | `5.1.1` | Shahriyar Shehab | Bijoy Unicode-style keyboard layout adapted for Avro Keyboard |
| [UniBijoy.avrolayout](./UniBijoy.avrolayout) | `UniBijoy` | `4` | OmicronLab (`www.omicronlab.com`) | OmicronLab UniBijoy Unicode layout |

---

## Installation

### Installing a Skin (`.avroskin`)
1. Download any `.avroskin` file above.
2. Double-click the `.avroskin` file to install it automatically, **or** open **Avro Keyboard → Settings / Skin Manager** and import the file.
3. Select the imported skin in Avro Keyboard's Skin settings.

### Installing a Keyboard Layout (`.avrolayout`)
1. Download the desired `.avrolayout` file (`Bijoy Layout For Avro Keyboard.avrolayout` or `UniBijoy.avrolayout`).
2. Double-click the `.avrolayout` file to install it into Avro Keyboard, **or** import it through Avro Keyboard's Layout Manager.

---

## Toolbar Architecture

Each skin is built at `234 × 36` px with two group dividers at `x = 92` and `x = 195`:

| Control | XML Prefix | Size (`W × H`) | Position (`X, Y`) | Description |
|---|---|---|---|---|
| Avro Logo | `AvroIcon` | `30 × 28` px | `(4, 4)` | Main Avro menu / emblem button |
| Mode Pill | `KeyboardMode` | `52 × 18` px | `(36, 4)` | `English` / `বাংলা` toggle indicator |
| Layout Bar | `KeyboardLayout` | `52 × 9` px | `(36, 23)` | Dropdown bar stacked under the mode pill |
| Layout Viewer | `LayoutViewer` | `30 × 28` px | `(97, 4)` | Opens the visual keyboard layout viewer |
| Avro Mouse | `AvroMouse` | `30 × 28` px | `(129, 4)` | Opens Avro Mouse click-to-type |
| Tools | `Tools` | `30 × 28` px | `(161, 4)` | Opens Avro settings & tools menu |
| Exit | `Exit` | `30 × 28` px | `(200, 4)` | Exits Avro Keyboard |

---

## Customizing Icons & Themes

Both build scripts run on **Windows PowerShell** using .NET `System.Drawing` (`GDI+`) and store all skin bitmaps as 32bpp BMP inside the `.avroskin` XML files.

### 1. Edit Icons Manually (`icons/`)

Edit any transparent PNG inside [`icons/`](icons/README.md) (see [`icons/README.md`](icons/README.md) for exact canvas sizes and state behavior):

- Each control folder contains `normal.png`, `over.png`, and `down.png`.
- Leave `over.png` or `down.png` empty (`0` bytes) to reuse `normal.png` automatically.
- **Monochrome / single-color transparent PNGs** are automatically tinted to each theme's `Fg`, `OverFg`, and `DownFg` colors.
- **Multi-color transparent PNGs** are composited onto each pill while preserving your custom colors.
- **High-resolution PNGs** are cleanly downscaled to the control's target dimensions.
- Removing or emptying `normal.png` falls back to the built-in vector/mask renderer in [`scripts/build-skins.ps1`](scripts/build-skins.ps1).

### 2. Edit Theme Colors or Geometry

Modify the `$themes` table in [`scripts/build-skins.ps1`](scripts/build-skins.ps1) to tweak colors, pill corner radius (`PillRadius`), mode accents (`dot`, `underline`, `stripe`, `none`), or divider styles (`dots`, `solid`, `tapered`, `segmented`).

### 3. Rebuild Skins & Previews

Rebuild all `.avroskin` files from `icons/` and the `$themes` table:

```powershell
.\scripts\build-skins.ps1
```

Regenerate embedded `<Preview>` BMPs inside every `.avroskin` file, normalize bitmaps to 32bpp, and export `2×` two-state (`English` + `বাংলা`) PNG previews to `previews/`:

```powershell
.\scripts\update-previews.ps1
```

Optional script flags:
- `.\scripts\build-skins.ps1 -ExportIcons` — resets all `icons/*/normal.png` starter files back to the built-in icons.
- `.\scripts\build-skins.ps1 -TemplateFile "Rose Pine Mini.avroskin"` — specifies the template `.avroskin` XML file.
- `.\scripts\update-previews.ps1 -PngScale 2` — controls the PNG export scale factor (default `2`).

---

## Project Structure

```text
.
├── Bijoy Layout For Avro Keyboard.avrolayout
├── UniBijoy.avrolayout
├── Marshmallow White.avroskin
├── Obsidian.avroskin
├── Rose Pine Mini.avroskin
├── Rose Pine Moon.avroskin
├── icons/
│   ├── README.md
│   ├── avro-icon/                # 30×28 px (normal.png, over.png, down.png)
│   ├── avro-mouse/               # 30×28 px
│   ├── exit/                     # 30×28 px
│   ├── keyboard-layout/          # 52×9 px
│   ├── keyboard-mode/
│   │   ├── bangla/               # 52×18 px
│   │   └── english/              # 52×18 px
│   ├── layout-viewer/            # 30×28 px
│   └── tools/                    # 30×28 px
├── previews/
│   ├── marshmallow-white.png
│   ├── obsidian.png
│   ├── rose-pine-mini.png
│   └── rose-pine-moon.png
├── scripts/
│   ├── build-skins.ps1
│   └── update-previews.ps1
└── README.md
```

---

## Credits

- **Skins, `Uni-Bijoy` layout adaptation, and build tooling:** Shahriyar Shehab
- **Avro Keyboard & `UniBijoy` layout:** [OmicronLab](https://www.omicronlab.com/)
- **Color Palette Inspirations:** [Rosé Pine](https://rosepinetheme.com/) (Dawn, Main, Moon) and Obsidian Dark
