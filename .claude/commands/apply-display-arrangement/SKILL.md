---
name: apply-display-arrangement
description: Apply display arrangement for head pointer sensitivity. Supports seven sensitivity levels (none, low, medium, medium medium high, medium high, high, ultra high) with different virtual screen configurations. Triggers on "apply display arrangement", "set up displays", "configure monitors", "none/low/medium/medium medium high/medium high/high/ultra high sensitivity", "reset displays".
---

# Apply Display Arrangement

Configures virtual screens and physical displays for head pointer sensitivity. Creates a diagonal chain of virtual screens leading to the external monitor, with the built-in display centered below.

**Sensitivity levels:** None → Low → Medium → Medium Medium High → Medium High → High → Ultra High (more screens = more sensitivity)

## Sensitivity Configurations

Choose a sensitivity level based on how much head pointer sensitivity you need. Levels are listed low → high (bigger bounding box = more sensitivity).

> **Every virtual-screen dimension is kept ≤ 7600px on purpose.** BetterDisplay cannot connect a virtual screen whose width or height is ~7700px or larger, so larger bounding boxes are built from more screens rather than bigger ones. See [Maximum Virtual Screen Dimension](#maximum-virtual-screen-dimension). (Low and Medium below have been run end-to-end; the higher levels use the exact same screen pattern with all dimensions ≤ 7600px.)

### None (Reset)

```bash
scripts/apply-arrangement.sh -l ""
```

- **0 screens**: No virtual screens
- Removes all existing virtual screens
- Sets up physical displays (external monitor + built-in) only
- **0MB additional RAM**

### Low Sensitivity

```bash
scripts/apply-arrangement.sh -l "4000,500,500,4000"
```

- **2 screens**: 500x4000, 4000x500
- **~4,500 x 4,500 pixel bounding box extension**
- **~16MB total RAM**

### Medium Sensitivity

```bash
scripts/apply-arrangement.sh -l "3750,500,500,3750,3750,500,500,3750"
```

- **4 screens**: 500x3750, 3750x500, 500x3750, 3750x500
- **~8,500 x 8,500 pixel bounding box extension**
- **~30MB total RAM**

### Medium Medium High Sensitivity

```bash
scripts/apply-arrangement.sh -l "5000,500,500,5000,5000,500,500,5000"
```

- **4 screens**: 500x5000, 5000x500, 500x5000, 5000x500
- **~11,000 x 11,000 pixel bounding box extension**
- **~40MB total RAM**

### Medium High Sensitivity

```bash
scripts/apply-arrangement.sh -l "6000,500,500,6000,6000,500,500,6000"
```

- **4 screens**: 500x6000, 6000x500, 500x6000, 6000x500
- **~13,000 x 13,000 pixel bounding box extension**
- **~48MB total RAM**

### High Sensitivity

```bash
scripts/apply-arrangement.sh -l "5500,500,500,5500,5500,500,500,5500,5500,500,500,5500"
```

- **6 screens**: 500x5500, 5500x500 (×3 pairs)
- **~18,000 x 18,000 pixel bounding box extension**
- **~66MB total RAM**

### Ultra High Sensitivity

```bash
scripts/apply-arrangement.sh -l "7600,500,500,7600,7600,500,500,7600,7600,500,500,7600"
```

- **6 screens**: 500x7600, 7600x500 (×3 pairs)
- **~24,300 x 24,300 pixel bounding box extension**
- **~91MB total RAM**
- This is the **practical ceiling**: 6 screens (the recommended max) × the ~7600px dimension cap ≈ 24,300px. A larger box would need more than 6 screens.

## Usage

```bash
# Custom dimensions (recommended)
scripts/apply-arrangement.sh -l "h1,w1,h2,w2,..."

# Square screens (same size for all)
scripts/apply-arrangement.sh -s SIZE -n COUNT
```

### Flags

| Flag | Description | Default |
|------|-------------|---------|
| `-s SIZE` | Size of each square virtual screen (pixels) | 7600 |
| `-n COUNT` | Number of virtual screens to create | 3 |
| `-l LIST` | Comma-separated height,width pairs for each screen | - |
| `-h` | Show help message | - |

**Note:** Use either `-s`/`-n` for uniform squares OR `-l` for custom dimensions, not both. Every dimension must be ≤ ~7600px (see [Maximum Virtual Screen Dimension](#maximum-virtual-screen-dimension)); the `-s` default is **7600** (just under the cap) — don't raise it above ~7600 or the screens won't connect.

### Other Configurations

```bash
# Custom bounding box from skinny rectangles (every dimension must be <= ~7600px)
./apply-arrangement.sh -l "6000,500,500,6000"

# Testing - verify arrangement works (small square screens)
./apply-arrangement.sh -s 1000 -n 2
```

## Layout

```
Virtual screens arranged diagonally (corner-to-corner):

  [V1] ─┐
        └─ [V2] ─┐
                 └─ [V3] ─┐
                          └─ ... ─┐
                                  └─ [VN] ─┐
                                           └─ [External Monitor]
                                                      |
                                              [Built-in Display]
                                              (centered below)
```

Each virtual screen's bottom-right corner touches the next screen's top-left corner, forming a diagonal chain that ends at the external monitor.

When no external monitor is connected, the chain ends at the **built-in display** instead (laptop-only mode); the built-in becomes the anchor and the main display. See the laptop-only fallback note under [What the Script Does](#what-the-script-does).

## What the Script Does

1. **Ensures BetterDisplay is running** - Starts it if not already open
2. **Deletes all existing virtual screens** - Clean slate each time
3. **Gets external monitor position** - Uses it as the anchor (doesn't move it)
4. **Positions built-in display** - Centered horizontally below external monitor
5. **Creates virtual screens one at a time** - Starting from closest to anchor, working outward
6. **Sets each screen's resolution** - To the specified size
7. **Positions each screen** - Diagonally corner-to-corner
8. **Sets external monitor as main display** - Done last to prevent issues
9. **Moves all windows to main display** - So they're visible after arrangement

> **Laptop-only fallback:** If the external monitor is not connected, the script automatically switches to **laptop-only mode**, using the **built-in display as the anchor**. Virtual screens are still created (chained to the built-in's top-left corner) and the built-in is set as the main display last. Steps 3–4 above (external monitor resolution, centering the built-in below the external) are skipped. No flag is needed — detection is automatic.

## Prerequisites

- **BetterDisplay** must be installed (the script will start it if not running)
- **betterdisplaycli** must be at `~/.local/bin/betterdisplaycli`
- External monitor is **optional**; if connected it must be named "G34WQC A" (hardcoded in script). If not connected, the script falls back to laptop-only mode automatically.
- Built-in display must be named "Built-in Display"

## Known Limitations

### Maximum Virtual Screens

**Keep to 6 or fewer virtual screens.** Testing showed 12 screens caused severe system slowdown requiring a full restart.

### Maximum Virtual Screen Dimension

**Every virtual-screen width and height must be ≤ 7600px.** A screen created with a dimension of ~7700px or larger *is created but never connects* — it reports zero display modes, so it never gets a resolution or a position and does nothing. (Verified on this machine: `7500x500` and `7600x500` connect with valid modes; `7700x500` and `7800x500` do not. HiDPI on/off makes no difference; it is the raw dimension, not the pixel count or aspect ratio.) **7600px is the largest value that connects — there is essentially no headroom above it, so drop to ≤ 7500px if you want a safety margin.**

Consequence: build a larger bounding box from *more* skinny screens, not bigger ones. This is why the configs above cap each dimension at ≤ 7600px. Earlier configs that used 8000px dimensions (Medium and above) silently produced disconnected, unusable screens. The `-s` flag's default is set to **7600** to stay just under the cap.

### Minimum Skinny Dimension

The skinniest "safe" dimension is **500 pixels**. A skinny side below 500 (e.g. a 100px-tall bar) is marked "Unsafe" by BetterDisplay and won't activate. All configs above use 500px for the skinny side.

## Troubleshooting

### Screens not positioned correctly
- Run with fewer/smaller screens first to verify the approach works
- Check the debug output to see where positions diverge from targets

### Computer freezes
- Too many screens created too fast
- Increase delays in the script
- Start with smaller test (e.g., `-s 1000 -n 1`)

### Windows stuck on virtual screen
- The script should move windows to main display automatically
- If not, manually move windows or restart

### BetterDisplay not starting
- Try opening BetterDisplay manually first
- Check that it's installed correctly

## Files

| File | Purpose |
|------|---------|
| `scripts/apply-arrangement.sh` | Main script |
| `scripts/move-windows-to-main.scpt` | AppleScript to move windows |
| `SKILL.md` | This documentation |
| `references/BETTERDISPLAY-CLI.md` | BetterDisplay CLI reference (color profiles, optimizations, etc.) |

---

## Technical Notes

### macOS Auto-Repositioning Behavior

macOS automatically repositions displays to keep them "touching" (contiguous). This cannot be disabled.

When you set a display's position:
- If it would create a gap, macOS moves the display to eliminate the gap
- If it would overlap, macOS moves the display to be adjacent instead
- The display "snaps" to the nearest valid position that maintains contiguity

**Why screens are created closest-to-anchor first:**

With anchor (external monitor) at (0, 0), trying to create 2x 1000x1000 screens:

*Wrong approach (create V1 first, then V2):*
1. Create V1, target (-2000, -2000) → macOS moves V1 to (-1000, -1000) to touch anchor
2. Create V2, target (-1000, -1000) → V1 already there, macOS puts V2 side-by-side instead of diagonal

*Correct approach (create closest-to-anchor first):*
1. Create V2, target (-1000, -1000) → V2 touches anchor's top-left corner ✓
2. Create V1, target (-2000, -2000) → V1 touches V2's top-left corner ✓

### Why Main Display is Set Last

If set early, macOS may re-select a different main display during subsequent operations, leaving windows trapped on invisible virtual screens.

### Display Dimensions Reference

| Display | Resolution |
|---------|------------|
| External (G34WQC A) | 2048x858 @ 50Hz (mode 51) |
| Built-in Display | 1512x982 |
| Virtual screens | Configurable |

### RAM Usage

Virtual screen RAM scales with pixel count (~4 bytes/pixel):
- 7600x500 = ~15MB per screen
- 3750x500 = ~7.5MB per screen
- 2000x2000 = ~16MB per screen

Skinny rectangles achieve **far fewer pixels** for a similar bounding box (e.g. a 500px-tall bar extends the box as much as a square of the same width, at a fraction of the memory).

### CPU Optimization (colorsyncd)

The script sets all virtual screens to use **Generic RGB Profile** instead of device-specific profiles. This minimizes CPU usage from `colorsyncd`, which otherwise works harder with wide-gamut or device-calibrated profiles.

Additionally, **HiDPI is disabled** on virtual screens to reduce memory usage (HiDPI uses 4x pixels).

See [`references/BETTERDISPLAY-CLI.md`](references/BETTERDISPLAY-CLI.md) for more details on BetterDisplay CLI options and optimizations.
