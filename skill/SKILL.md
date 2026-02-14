---
name: apply-display-arrangement
description: Apply display arrangement for head pointer sensitivity. Supports seven sensitivity levels (none, low, medium, medium medium high, medium high, high, ultra high) with different virtual screen configurations. Triggers on "apply display arrangement", "set up displays", "configure monitors", "none/low/medium/medium medium high/medium high/high/ultra high sensitivity", "reset displays".
---

# Apply Display Arrangement

Configures virtual screens and physical displays for head pointer sensitivity. Creates a diagonal chain of virtual screens leading to the external monitor, with the built-in display centered below.

**Sensitivity levels:** None → Low → Medium → Medium Medium High → Medium High → High → Ultra High (more screens = more sensitivity)

## Sensitivity Configurations

Choose a sensitivity level based on how much head pointer sensitivity you need:

### None (Reset)

```bash
~/Desktop/Projects-active/mac-head-pointer-sensitivity-trick/skill/scripts/apply-arrangement.sh -l ""
```

- **0 screens**: No virtual screens
- Removes all existing virtual screens
- Sets up physical displays (external monitor + built-in) only
- **0MB additional RAM**

### Ultra High Sensitivity

```bash
~/Desktop/Projects-active/mac-head-pointer-sensitivity-trick/skill/scripts/apply-arrangement.sh -l "8000,500,500,8000,8000,500,500,8000,8000,500,500,8000"
```

- **6 screens**: 8000x500, 500x8000, 8000x500, 500x8000, 8000x500, 500x8000
- **~25,500 x 25,500 pixel bounding box extension**
- **~96MB total RAM**

### High Sensitivity

```bash
~/Desktop/Projects-active/mac-head-pointer-sensitivity-trick/skill/scripts/apply-arrangement.sh -l "8000,500,500,8000,8000,500,500,8000"
```

- **4 screens**: 8000x500, 500x8000, 8000x500, 500x8000
- **~17,000 x 17,000 pixel bounding box extension**
- **~64MB total RAM**

### Medium High Sensitivity

```bash
~/Desktop/Projects-active/mac-head-pointer-sensitivity-trick/skill/scripts/apply-arrangement.sh -l "8000,500,500,8000,4000,500,500,4000"
```

- **4 screens**: 8000x500, 500x8000, 4000x500, 500x4000
- **~12,500 x 12,500 pixel bounding box extension**
- **~48MB total RAM**

### Medium Sensitivity

```bash
~/Desktop/Projects-active/mac-head-pointer-sensitivity-trick/skill/scripts/apply-arrangement.sh -l "8000,500,500,8000"
```

- **2 screens**: 8000x500, 500x8000
- **~8,500 x 8,500 pixel bounding box extension**
- **~32MB total RAM**

### Medium Medium High Sensitivity

```bash
~/Desktop/Projects-active/mac-head-pointer-sensitivity-trick/skill/scripts/apply-arrangement.sh -l "8000,500,500,8000,2000,500,500,2000"
```

- **4 screens**: 8000x500, 500x8000, 2000x500, 500x2000
- **~10,500 x 10,500 pixel bounding box extension**
- **~40MB total RAM**

### Low Sensitivity

```bash
~/Desktop/Projects-active/mac-head-pointer-sensitivity-trick/skill/scripts/apply-arrangement.sh -l "4000,500,500,4000"
```

- **2 screens**: 4000x500, 500x4000
- **~4,500 x 4,500 pixel bounding box extension**
- **~16MB total RAM**

## Usage

```bash
# Custom dimensions (recommended)
~/Desktop/Projects-active/mac-head-pointer-sensitivity-trick/skill/scripts/apply-arrangement.sh -l "h1,w1,h2,w2,..."

# Square screens (same size for all)
~/Desktop/Projects-active/mac-head-pointer-sensitivity-trick/skill/scripts/apply-arrangement.sh -s SIZE -n COUNT
```

### Flags

| Flag | Description | Default |
|------|-------------|---------|
| `-s SIZE` | Size of each square virtual screen (pixels) | 8192 |
| `-n COUNT` | Number of virtual screens to create | 3 |
| `-l LIST` | Comma-separated height,width pairs for each screen | - |
| `-h` | Show help message | - |

**Note:** Use either `-s`/`-n` for uniform squares OR `-l` for custom dimensions, not both.

### Other Configurations

```bash
# Smaller bounding box, less RAM (~32MB)
./apply-arrangement.sh -l "8000,500,500,8000"

# Testing - verify arrangement works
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

## Prerequisites

- **BetterDisplay** must be installed (the script will start it if not running)
- **betterdisplaycli** must be at `~/.local/bin/betterdisplaycli`
- External monitor must be named "G34WQC A" (hardcoded in script)
- Built-in display must be named "Built-in Display"

## Known Limitations

### Maximum Virtual Screens

**Keep to 6 or fewer virtual screens.** Testing showed 12 screens caused severe system slowdown requiring a full restart.

### Minimum Skinny Dimension

The skinniest "safe" dimension is **500 pixels**. Dimensions like 8000x100 are marked "Unsafe" by BetterDisplay and won't activate.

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
| `BETTERDISPLAY-CLI.md` | BetterDisplay CLI reference (color profiles, optimizations, etc.) |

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

Virtual screen RAM scales with pixel count:
- 8000x8000 = ~256MB per screen
- 8000x500 = ~16MB per screen
- 2000x2000 = ~16MB per screen

Skinny rectangles achieve **8x fewer pixels** for similar bounding box.

### CPU Optimization (colorsyncd)

The script sets all virtual screens to use **Generic RGB Profile** instead of device-specific profiles. This minimizes CPU usage from `colorsyncd`, which otherwise works harder with wide-gamut or device-calibrated profiles.

Additionally, **HiDPI is disabled** on virtual screens to reduce memory usage (HiDPI uses 4x pixels).

See [`BETTERDISPLAY-CLI.md`](BETTERDISPLAY-CLI.md) for more details on BetterDisplay CLI options and optimizations.
