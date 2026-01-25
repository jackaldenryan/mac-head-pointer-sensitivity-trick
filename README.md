# Mac Head Pointer Sensitivity Trick

A trick to dramatically increase macOS head pointer sensitivity by creating large virtual screen area.

![Display arrangement showing virtual screens in diagonal chain](display-arrangement.png)

## The Problem

macOS Head Pointer (an accessibility feature that moves the cursor by tracking head movement) scales its sensitivity based on total screen area. With a single monitor, the sensitivity can feel sluggish—small head movements don't translate to enough cursor movement.

## The Solution

Create multiple large virtual screens arranged diagonally, extending the total screen area. The head pointer accessibility feature sees this larger area and increases cursor sensitivity accordingly. The virtual screens are positioned off to the side where they won't interfere with normal use.

The script uses **skinny rectangles** (e.g., 8000x500) instead of squares to minimize RAM usage—achieving 8x fewer pixels for the same bounding box extension.

**Result:** ~25,500 x 25,500 pixel bounding box extension using only ~96MB RAM.

## Requirements

- **macOS** with Head Pointer accessibility feature
- **[BetterDisplay](https://github.com/waydabber/BetterDisplay)** - Display management app for macOS
- **[BetterDisplay CLI](https://github.com/waydabber/BetterDisplay/wiki/CLI-access)** - Command-line interface for BetterDisplay (install to `~/.local/bin/betterdisplaycli`)

## Setup

1. Install [BetterDisplay](https://github.com/waydabber/BetterDisplay) (Pro license required for virtual screens)

2. Enable BetterDisplay CLI access:
   - Open BetterDisplay preferences
   - Enable CLI access
   - Install the CLI tool to `~/.local/bin/betterdisplaycli`

3. Run the arrangement script:
   ```bash
   ./skill/scripts/apply-arrangement.sh -l "8000,500,500,8000,8000,500,500,8000,8000,500,500,8000"
   ```

4. Enable Head Pointer in macOS:
   - System Settings → Accessibility → Pointer Control → Alternative Control Methods → Head Pointer

## Usage

The script is fully configurable—you can specify any number of virtual screens with any dimensions to tune sensitivity to your preference. More/larger screens = higher sensitivity.

### Recommended Configuration (Jack's Preferred)

```bash
./skill/scripts/apply-arrangement.sh -l "8000,500,500,8000,8000,500,500,8000,8000,500,500,8000"
```

Creates 6 skinny rectangles (alternating tall/wide). This is just what works well for me—adjust to your liking.

### Customizing

```bash
# Custom dimensions: -l "height1,width1,height2,width2,..."
# Each pair creates one virtual screen
./skill/scripts/apply-arrangement.sh -l "8000,500,500,8000"  # 2 screens, ~32MB RAM

# Uniform squares: -s SIZE -n COUNT
./skill/scripts/apply-arrangement.sh -s 8000 -n 3  # 3 screens at 8000x8000

# Start small to test
./skill/scripts/apply-arrangement.sh -s 1000 -n 2
```

**Tip:** Use skinny rectangles (`-l` flag) instead of squares (`-s` flag) to get the same sensitivity boost with much less RAM.

### Disable Virtual Screens

To disconnect virtual screens (saves RAM when not using head pointer):

```bash
~/.local/bin/betterdisplaycli set -type=VirtualScreen -connected=off
```

To reconnect:

```bash
~/.local/bin/betterdisplaycli set -type=VirtualScreen -connected=on
```

## How It Works

The script creates virtual screens arranged diagonally, corner-to-corner:

```
  [V1] ─┐
        └─ [V2] ─┐
                 └─ [V3] ─┐
                          └─ ... ─┐
                                  └─ [External Monitor]
                                             |
                                     [Built-in Display]
```

Using skinny rectangles (8000x500) instead of squares achieves **8x fewer pixels** for the same bounding box, dramatically reducing RAM usage.

## Claude Skill

This repository includes a [Claude Code](https://claude.ai/code) skill in the `skill/` folder. If you use Claude Code, the skill provides an interface to run this trick with natural language commands like "apply display arrangement" or "set up displays".

See [`skill/SKILL.md`](skill/SKILL.md) for skill documentation.

## Limitations

- **Maximum 6 virtual screens** - More can cause system slowdown requiring restart
- **Minimum dimension: 500px** - Skinnier dimensions are marked "Unsafe" by BetterDisplay
- **Hardcoded monitor names** - Script expects "G34WQC A" and "Built-in Display" (edit script for different monitors)

## License

MIT
