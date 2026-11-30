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

All skins share a compact `230 × 36` px toolbar layout with 5 active controls (`AvroIcon`, `KeyboardMode`, `KeyboardLayout`, `Tools`, `Exit`), grouped by two vertical dividers (`LayoutViewer`, `AvroMouse`, `Web`, and `Help` are disabled).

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

### Catppuccin Mocha (`v1.0`)

Warm espresso-charcoal Catppuccin Mocha toolbar (`#1E1E2E`) with `6.5px` pills, top-cap tab indicators (`#89B4FA` / `#94E2D5`), notched dividers, a peach Avro emblem (`#FAB387`), mauve controls (`#CBA6F7`), and a teal Bangla badge.

![Catppuccin Mocha skin preview](previews/catppuccin-mocha.png)

- **Download:** [Catppuccin Mocha.avroskin](<./Catppuccin Mocha.avroskin>)

### Nord Frost (`v1.0`)

Arctic Polar Night slate toolbar (`#2E3440`) with crisp `4px` pills, Nordic bracket dividers, an English-ring to Bangla-bullseye toggle indicator, frost-cyan controls (`#88C0D0`), and an Aurora red exit cue (`#BF616A`).

![Nord Frost skin preview](previews/nord-frost.png)

- **Download:** [Nord Frost.avroskin](<./Nord Frost.avroskin>)

### Tokyo Night (`v1.0`)

Electric midnight-blue Tokyo Night toolbar (`#1A1B26`) with `4.5px` pills, glowing neon-bar mode indicators, neon-core dividers, electric blue controls (`#7AA2F7`), a violet Avro emblem (`#BB9AF7`), and coral-red exit feedback (`#F7768E`).

![Tokyo Night skin preview](previews/tokyo-night.png)

- **Download:** [Tokyo Night.avroskin](<./Tokyo Night.avroskin>)

### Matcha Cream (`v1.0`)

Botanical oat-paper light toolbar (`#F3F5EE`) featuring organic `8px` pills, alternating leaf-dot dividers, soft pill-tab indicators, a terracotta Avro emblem (`#C26D4A`), deep forest-ink controls (`#2F3E2E`), and a pine-teal Bangla badge (`#2B6E63`).

![Matcha Cream skin preview](previews/matcha-cream.png)

- **Download:** [Matcha Cream.avroskin](<./Matcha Cream.avroskin>)

### Forest Dusk (`v1.0`)

Deep woodland evening toolbar (`#1E2318`) — rich bark-brown base, `7px` moss-green pills, alternating leaf-dot dividers (`#7AAD5A`), an amber ember Avro mark (`#E0A852`), dew-teal Bangla badge (`#5ABBA0`), soft pilltab mode indicators, and a crimson-berry exit cue (`#C0523A`). A golden-hour walk through the forest.

- **Download:** [Forest Dusk.avroskin](<./Forest Dusk.avroskin>)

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

Each skin is built at `230 × 36` px with two group dividers at `x = 39` and `x = 159`, pairing a full-height language pill and layout-selector pill side by side:

| Control | XML Prefix | Size (`W × H`) | Position (`X, Y`) | Description |
|---|---|---|---|---|
| Avro Logo | `AvroIcon` | `30 × 28` px | `(4, 4)` | Main Avro menu / emblem button |
| Language Mode | `KeyboardMode` | `66 × 28` px | `(44, 4)` | `English` / `বাংলা` toggle pill |
| Layout Selector | `KeyboardLayout` | `42 × 28` px | `(112, 4)` | Layout-grid + chevron dropdown selector |
| Tools | `Tools` | `30 × 28` px | `(164, 4)` | Opens Avro settings & tools menu |
| Exit | `Exit` | `30 × 28` px | `(196, 4)` | Exits Avro Keyboard |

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

Modify the `$themes` table in [`scripts/build-skins.ps1`](scripts/build-skins.ps1) to tweak colors, pill corner radius (`PillRadius`), mode accents (`dot`, `underline`, `stripe`, `topcap`, `ring`, `bullseye`, `neonbar`, `pilltab`, `none`), or divider styles (`dots`, `solid`, `tapered`, `segmented`, `notch`, `brackets`, `neon`, `leaf`).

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
├── Catppuccin Mocha.avroskin
├── Marshmallow White.avroskin
├── Matcha Cream.avroskin
├── Nord Frost.avroskin
├── Obsidian.avroskin
├── Rose Pine Mini.avroskin
├── Rose Pine Moon.avroskin
├── Tokyo Night.avroskin
├── icons/
│   ├── README.md
│   ├── avro-icon/                # 30×28 px (normal.png, over.png, down.png)
│   ├── exit/                     # 30×28 px
│   ├── keyboard-layout/          # 42×28 px
│   ├── keyboard-mode/
│   │   ├── bangla/               # 66×28 px
│   │   └── english/              # 66×28 px
│   └── tools/                    # 30×28 px
├── previews/
│   ├── catppuccin-mocha.png
│   ├── marshmallow-white.png
│   ├── matcha-cream.png
│   ├── nord-frost.png
│   ├── obsidian.png
│   ├── rose-pine-mini.png
│   ├── rose-pine-moon.png
│   └── tokyo-night.png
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
