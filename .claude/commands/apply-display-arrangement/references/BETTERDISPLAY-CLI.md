# BetterDisplay CLI Reference

Quick reference for BetterDisplay CLI commands relevant to virtual screen management.

## Basic Syntax

```bash
betterdisplaycli <operation> [parameters]
```

## Operations

| Operation | Description |
|-----------|-------------|
| `create` | Create a device (use `-type=VirtualScreen`) |
| `set` | Set a value |
| `get` | Get a value |
| `toggle` | Toggle a boolean value |
| `discard` | Delete devices (use `-type=VirtualScreen` to delete all virtual screens) |
| `perform` | Perform a command (no value expected) |

## Device Identification

| Parameter | Description |
|-----------|-------------|
| `-tagID=<id>` | Identify by BetterDisplay's unique numeric ID |
| `-name=<name>` | Identify by displayed name |
| `-nameLike=<partial>` | Identify by partial name (case insensitive) |
| `-type=<type>` | Filter by type: `Display`, `VirtualScreen`, `DisplayGroup` |
| `-displayWithMouse` | Identify display with mouse cursor |
| `-displayWithMainStatus` | Identify the main display |

## Virtual Screen Creation Parameters

| Parameter | Description |
|-----------|-------------|
| `-virtualScreenName=<name>` | Name of the virtual screen |
| `-aspectWidth=<n>` | Aspect width |
| `-aspectHeight=<n>` | Aspect height |
| `-useResolutionList=on` | Use custom resolution list instead of generated |
| `-resolutionList=<WxH>` | Resolution in `WIDTHxHEIGHT` format |
| `-virtualScreenHiDPI=off` | Disable HiDPI (reduces memory usage) |
| `-connected=on` | Connect the virtual screen immediately |

### Example: Create Virtual Screen

```bash
betterdisplaycli create -type=VirtualScreen \
    -virtualScreenName="MyVirtual" \
    -aspectWidth=16 \
    -aspectHeight=1 \
    -useResolutionList=on \
    -resolutionList="8000x500" \
    -virtualScreenHiDPI=off \
    -connected=on
```

## Display Settings

### Position and Resolution

| Parameter | Description |
|-----------|-------------|
| `-placement=<XxY>` | Position in global coordinates (e.g., `-500x-500`) |
| `-resolution=<WxH>` | Display resolution |
| `-displayModeNumber=<n>` | Set display mode by number |
| `-main=on` | Set as main display |

### Color Profile (Important for CPU Usage)

| Parameter | Description |
|-----------|-------------|
| `-colorProfileURL=<url>` | Set color profile by URL/path |
| `-colorProfileReset` | Reset to factory color profile |

**To minimize CPU usage from `colorsyncd`, use Generic RGB Profile:**

```bash
betterdisplaycli set -tagID=<id> -colorProfileURL="file:///System/Library/ColorSync/Profiles/Generic%20RGB%20Profile.icc"
```

### Available System Color Profiles

| Profile | Path |
|---------|------|
| Generic RGB | `file:///System/Library/ColorSync/Profiles/Generic%20RGB%20Profile.icc` |
| sRGB | `file:///System/Library/ColorSync/Profiles/sRGB%20Profile.icc` |
| Display P3 | `file:///System/Library/ColorSync/Profiles/Display%20P3.icc` |
| Adobe RGB | `file:///System/Library/ColorSync/Profiles/AdobeRGB1998.icc` |

List all installed profiles:
```bash
betterdisplaycli get -installedColorProfileURLs
```

## Information Retrieval

```bash
# List all virtual screens with identifiers
betterdisplaycli get -type=VirtualScreen -identifiers

# Get display modes for a virtual screen
betterdisplaycli get -tagID=<id> -displayModeList

# Get current placement
betterdisplaycli get -tagID=<id> -placement

# Get current display mode
betterdisplaycli get -tagID=<id> -displayMode
```

## Optimizing Virtual Screens for Low Resource Usage

When creating virtual screens purely for extending screen area (e.g., head pointer sensitivity), use these optimizations:

### 1. Disable HiDPI

HiDPI modes use 4x the pixels. Disable when not needed:

```bash
# On creation
betterdisplaycli create -type=VirtualScreen ... -virtualScreenHiDPI=off

# On existing screen
betterdisplaycli set -tagID=<id> -virtualScreenHiDPI=off
```

### 2. Use Generic RGB Color Profile

Device-specific and wide-gamut profiles cause `colorsyncd` to work harder:

```bash
betterdisplaycli set -tagID=<id> -colorProfileURL="file:///System/Library/ColorSync/Profiles/Generic%20RGB%20Profile.icc"
```

### 3. Suspend Image Adjustments

Disables software color/image adjustments (except brightness), reducing GPU processing overhead:

```bash
betterdisplaycli set -tagID=<id> -suspendImageAdjustments=on
```

### 4. Use Skinny Rectangles

Instead of 8000x8000 (64M pixels), use 8000x500 + 500x8000 (8M pixels) for the same bounding box extension.

## Complete Example: Create Optimized Virtual Screen

```bash
#!/bin/bash
CLI=~/.local/bin/betterdisplaycli
GENERIC_RGB="file:///System/Library/ColorSync/Profiles/Generic%20RGB%20Profile.icc"

# Create virtual screen
$CLI create -type=VirtualScreen \
    -virtualScreenName="V1" \
    -aspectWidth=16 \
    -aspectHeight=1 \
    -useResolutionList=on \
    -resolutionList="8000x500" \
    -virtualScreenHiDPI=off \
    -connected=on

sleep 2

# Get the tag ID
TAG_ID=$($CLI get -name="V1" -identifier=tagID | head -1)

# Set color profile to Generic RGB
$CLI set -tagID="$TAG_ID" -colorProfileURL="$GENERIC_RGB"

# Suspend image adjustments to reduce GPU overhead
$CLI set -tagID="$TAG_ID" -suspendImageAdjustments=on

# Position the screen
$CLI set -tagID="$TAG_ID" -placement="-8000x-500"
```

## Cleanup

```bash
# Disconnect all virtual screens (preserves them)
betterdisplaycli set -type=VirtualScreen -connected=off

# Reconnect all virtual screens
betterdisplaycli set -type=VirtualScreen -connected=on

# Delete all virtual screens permanently
betterdisplaycli discard -type=VirtualScreen
```

## Troubleshooting

### High colorsyncd CPU
- Set color profile to Generic RGB on all virtual screens
- Device-specific profiles (those in `/Library/ColorSync/Profiles/Displays/`) cause extra work

### High Memory Usage
- Use skinny rectangles instead of squares
- Disable HiDPI with `-virtualScreenHiDPI=off`
- Reduce total virtual screen count (max 6 recommended)

### Display Positioning Issues
- Create screens one at a time, positioning each before creating the next
- macOS auto-repositions displays to keep them touching
- Use tag ID for positioning after creation (names may have duplicates)
