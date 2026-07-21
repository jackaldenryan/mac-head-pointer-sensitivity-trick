#!/bin/bash
# apply-arrangement.sh
# Configures virtual screens and physical displays for head pointer sensitivity
#
# Usage: ./apply-arrangement.sh -s SIZE -n COUNT
#        ./apply-arrangement.sh -l "h1,w1,h2,w2,..."
#   -s SIZE   Size of each square virtual screen (e.g., 2000 or 7600; max ~7600)
#   -n COUNT  Number of virtual screens to create
#   -l LIST   Comma-separated list of height,width pairs for each screen
#
# APPROACH (experimental):
#   - External monitor is treated as the ANCHOR (not moved)
#   - Built-in display is positioned first (before virtual screens exist)
#   - Virtual screens are created ONE AT A TIME, each positioned before the next is created
#   - External monitor is set as main LAST
#   See NOTES.md for details on why this approach was chosen.
#
# LAPTOP-ONLY FALLBACK:
#   - If the external monitor is NOT connected, the BUILT-IN display becomes the
#     ANCHOR instead. Virtual screens are still created (chained to the built-in's
#     top-left corner) and the built-in is set as main LAST. All external-monitor
#     steps (resolution, centering the built-in below it, set-main) are skipped.

set -e

# ============================================================================
# Configuration
# ============================================================================

CLI=~/.local/bin/betterdisplaycli
SCRIPT_DIR="$(dirname "$0")"

# Color profile for virtual screens (Generic RGB minimizes colorsyncd CPU usage)
GENERIC_RGB_PROFILE="file:///System/Library/ColorSync/Profiles/Generic%20RGB%20Profile.icc"

# External monitor constants
EXTERNAL_MONITOR_NAME="G34WQC A"
EXTERNAL_MONITOR_MODE=51  # 2048x858 @ 50Hz
EXTERNAL_WIDTH=2048
EXTERNAL_HEIGHT=858

# Built-in display constants
BUILTIN_DISPLAY_NAME="Built-in Display"
BUILTIN_WIDTH=1512

# Default values
DEFAULT_SIZE=7600  # kept under the ~7600px virtual-screen dimension cap (see SKILL.md)
DEFAULT_COUNT=3

# ============================================================================
# Helper Functions
# ============================================================================

usage() {
    cat << EOF
Usage: $(basename "$0") [-s SIZE] [-n COUNT]
       $(basename "$0") -l "h1,w1,h2,w2,..."

Configure virtual screens and physical displays for head pointer sensitivity.

Options:
  -s SIZE   Size of each virtual screen (default: $DEFAULT_SIZE)
            Creates square screens of SIZE x SIZE
  -n COUNT  Number of virtual screens (default: $DEFAULT_COUNT)
  -l LIST   Comma-separated list of height,width pairs for each screen
            Format: "height1,width1,height2,width2,..."
            V1 uses first pair, V2 uses second pair, etc.
  -h        Show this help message

Examples:
  $(basename "$0") -s 7600 -n 3                  # 3 large screens (7600x7600)
  $(basename "$0") -s 2000 -n 5                  # 5 small screens (2000x2000)
  $(basename "$0") -l "1000,2000,2000,1000"      # 2 screens: 1000x2000 and 2000x1000

Layout:
  Virtual screens are arranged diagonally (corner-to-corner).
  External monitor's top-left touches last virtual screen's bottom-right.
  Built-in display is centered horizontally below external monitor.
EOF
    exit 0
}

log() {
    echo "  $1"
}

debug() {
    echo "    [DEBUG] $1"
}

error() {
    echo "ERROR: $1" >&2
    exit 1
}

warn() {
    # Write to stderr so warnings are never captured by $(...) command
    # substitution (e.g. in the get_*_position helpers, where a captured
    # warning would corrupt the parsed coordinates and break arithmetic).
    echo "  WARNING: $1" >&2
}

ensure_betterdisplay_running() {
    if ! pgrep -x "BetterDisplay" > /dev/null; then
        log "Starting BetterDisplay..."
        open -a "BetterDisplay"
        sleep 5  # Give it time to fully start
    fi
}

check_prerequisites() {
    if [ ! -x "$CLI" ]; then
        error "BetterDisplay CLI not found at $CLI"
    fi

    if [ ! -f "$SCRIPT_DIR/move-windows-to-main.scpt" ]; then
        warn "Window move script not found, windows will not be repositioned"
    fi
}

# ============================================================================
# Display Info Functions (for logging/verification)
# ============================================================================

get_display_position_by_tag() {
    local tag_id=$1
    $CLI get -tagID="$tag_id" -placement 2>/dev/null | head -1 || echo "unknown"
}

get_display_resolution_by_tag() {
    local tag_id=$1
    # Get the current display mode info
    local mode_info
    mode_info=$($CLI get -tagID="$tag_id" -displayMode 2>/dev/null | head -1 || echo "")
    if [ -n "$mode_info" ]; then
        echo "$mode_info"
    else
        echo "unknown"
    fi
}

get_display_position_by_name() {
    local name=$1
    $CLI get -name="$name" -placement 2>/dev/null | head -1 || echo "unknown"
}

get_display_resolution_by_name() {
    local name=$1
    $CLI get -name="$name" -displayMode 2>/dev/null | head -1 || echo "unknown"
}

log_all_display_states() {
    log "--- Current Display States ---"

    # External monitor
    if [ "${EXTERNAL_CONNECTED:-true}" = true ]; then
        local ext_pos ext_res
        ext_pos=$(get_display_position_by_name "$EXTERNAL_MONITOR_NAME")
        ext_res=$(get_display_resolution_by_name "$EXTERNAL_MONITOR_NAME")
        log "  External ($EXTERNAL_MONITOR_NAME): pos=$ext_pos res=$ext_res"
    else
        log "  External ($EXTERNAL_MONITOR_NAME): not connected"
    fi

    # Built-in display
    local builtin_pos builtin_res
    builtin_pos=$(get_display_position_by_name "$BUILTIN_DISPLAY_NAME")
    builtin_res=$(get_display_resolution_by_name "$BUILTIN_DISPLAY_NAME")
    log "  Built-in ($BUILTIN_DISPLAY_NAME): pos=$builtin_pos res=$builtin_res"

    # Virtual screens
    local vs_info
    vs_info=$($CLI get -type=VirtualScreen -identifiers 2>/dev/null || echo "")
    if [ -n "$vs_info" ]; then
        # Get all virtual screen tag IDs and names
        echo "$vs_info" | grep -E '"name"|"tagID" :' | paste - - | while read -r line; do
            local name tag_id pos res
            name=$(echo "$line" | awk -F'"' '{print $4}')
            tag_id=$(echo "$line" | awk -F'"' '{print $8}')
            if [ -n "$tag_id" ]; then
                pos=$(get_display_position_by_tag "$tag_id")
                res=$(get_display_resolution_by_tag "$tag_id")
                log "  Virtual ($name, tag=$tag_id): pos=$pos res=$res"
            fi
        done
    else
        log "  (No virtual screens)"
    fi

    log "-------------------------------"
}

# ============================================================================
# External Monitor Functions (Anchor)
# ============================================================================

external_monitor_connected() {
    # Returns success (0) if the external monitor is connected, failure (1) if not.
    # A connected display reports a valid "XxY" placement; a disconnected one
    # reports nothing on stdout (BetterDisplay prints "Failed." to stderr, which
    # we discard). Always call this in a conditional so `set -e` ignores a false.
    local placement
    placement=$($CLI get -name="$EXTERNAL_MONITOR_NAME" -placement 2>/dev/null | head -1 || echo "")
    [[ "$placement" =~ ^-?[0-9]+x-?[0-9]+$ ]]
}

get_external_monitor_position() {
    # Get the current position of the external monitor (our anchor)
    # Returns "X Y" format
    local placement
    placement=$($CLI get -name="$EXTERNAL_MONITOR_NAME" -placement 2>/dev/null | head -1 || echo "")

    if [ -z "$placement" ]; then
        warn "Could not get external monitor position, assuming 0x0"
        echo "0 0"
        return
    fi

    # Parse "XxY" format to "X Y"
    echo "$placement" | tr 'x' ' '
}

set_external_monitor_resolution() {
    log "Setting external monitor resolution to mode $EXTERNAL_MONITOR_MODE..."
    if ! $CLI set -name="$EXTERNAL_MONITOR_NAME" -displayModeNumber=$EXTERNAL_MONITOR_MODE 2>/dev/null; then
        warn "Failed to set external monitor resolution"
    fi
    sleep 1

    # Verify
    local actual_res actual_pos
    actual_res=$(get_display_resolution_by_name "$EXTERNAL_MONITOR_NAME")
    actual_pos=$(get_display_position_by_name "$EXTERNAL_MONITOR_NAME")
    debug "External monitor after resolution change: pos=$actual_pos res=$actual_res"
}

set_main_display() {
    log "Setting external monitor as main display..."
    if ! $CLI set -name="$EXTERNAL_MONITOR_NAME" -main=on 2>/dev/null; then
        warn "Failed to set main display"
    fi
    sleep 1
}

# ============================================================================
# Built-in Display Functions
# ============================================================================

position_builtin_display_centered_below_anchor() {
    local anchor_x=$1
    local anchor_y=$2

    # Calculate centered position below external monitor (anchor)
    local builtin_x=$((anchor_x + (EXTERNAL_WIDTH - BUILTIN_WIDTH) / 2))
    local builtin_y=$((anchor_y + EXTERNAL_HEIGHT))

    log "Positioning built-in display..."
    debug "Target position: ($builtin_x, $builtin_y)"

    if ! $CLI set -name="$BUILTIN_DISPLAY_NAME" -placement="${builtin_x}x${builtin_y}" 2>/dev/null; then
        warn "Failed to position built-in display"
    fi
    sleep 1

    # Verify
    local actual_pos
    actual_pos=$(get_display_position_by_name "$BUILTIN_DISPLAY_NAME")
    debug "Built-in display actual position: $actual_pos"
}

get_builtin_display_position() {
    # Get the current position of the built-in display (the anchor in laptop-only
    # mode). Returns "X Y" format. As the main display it normally sits at 0x0.
    local placement
    placement=$($CLI get -name="$BUILTIN_DISPLAY_NAME" -placement 2>/dev/null | head -1 || echo "")

    if [ -z "$placement" ]; then
        warn "Could not get built-in display position, assuming 0x0"
        echo "0 0"
        return
    fi

    # Parse "XxY" format to "X Y"
    echo "$placement" | tr 'x' ' '
}

set_builtin_as_main() {
    log "Setting built-in display as main display..."
    if ! $CLI set -name="$BUILTIN_DISPLAY_NAME" -main=on 2>/dev/null; then
        warn "Failed to set built-in display as main"
    fi
    sleep 1
}

# ============================================================================
# Virtual Screen Functions
# ============================================================================

clear_all_virtual_screens() {
    log "Deleting all existing virtual screens..."
    $CLI discard -type=VirtualScreen 2>/dev/null || true
    sleep 3  # Give BetterDisplay time to clean up

    # Verify they're actually gone
    local remaining
    remaining=$($CLI get -type=VirtualScreen -identifiers 2>/dev/null | grep -c '"tagID"' 2>/dev/null) || remaining=0
    if [ "$remaining" -gt 0 ] 2>/dev/null; then
        warn "Still found $remaining virtual screens after discard, trying again..."
        $CLI discard -type=VirtualScreen 2>/dev/null || true
        sleep 3
        remaining=$($CLI get -type=VirtualScreen -identifiers 2>/dev/null | grep -c '"tagID"' 2>/dev/null) || remaining=0
    fi
    debug "Virtual screens remaining after clear: $remaining"
}

find_resolution_mode() {
    local tag_id=$1
    local width=$2
    local height=$3

    # If height not provided, assume square (width x width)
    if [ -z "$height" ]; then
        height=$width
    fi

    # Find mode number for the requested resolution
    # First try: prefer non-HiDPI, non-Unsafe
    local mode
    mode=$($CLI get -tagID="$tag_id" -displayModeList 2>/dev/null | \
        grep -E "^[0-9]+ - ${width}x${height} " | \
        grep -v "Unsafe" | \
        grep -v "HiDPI" | \
        head -1 | \
        awk '{print $1}')

    # Fallback: allow Unsafe modes (needed for extreme aspect ratios)
    if [ -z "$mode" ]; then
        mode=$($CLI get -tagID="$tag_id" -displayModeList 2>/dev/null | \
            grep -E "^[0-9]+ - ${width}x${height} " | \
            grep -v "HiDPI" | \
            head -1 | \
            awk '{print $1}')
    fi

    # Last resort: any matching mode including HiDPI
    if [ -z "$mode" ]; then
        mode=$($CLI get -tagID="$tag_id" -displayModeList 2>/dev/null | \
            grep -E "^[0-9]+ - ${width}x${height} " | \
            head -1 | \
            awk '{print $1}')
    fi

    echo "$mode"
}

create_and_position_virtual_screen() {
    local index=$1
    local width=$2
    local height=$3
    local target_x=$4
    local target_y=$5
    local timestamp=$6

    # Use unique name with timestamp to avoid any caching/collision issues
    local screen_name="V${index}-${timestamp}"

    log "Creating virtual screen $screen_name..."
    debug "Target: ${width}x${height} at ($target_x, $target_y)"

    # Calculate aspect ratio (simplify by GCD)
    local gcd_val a b temp
    a=$width
    b=$height
    while [ "$b" -ne 0 ]; do
        temp=$((a % b))
        a=$b
        b=$temp
    done
    gcd_val=$a
    local aspect_w=$((width / gcd_val))
    local aspect_h=$((height / gcd_val))

    # Create the virtual screen (with HiDPI disabled to reduce memory usage)
    if ! $CLI create -type=VirtualScreen \
        -virtualScreenName="$screen_name" \
        -aspectWidth="$aspect_w" \
        -aspectHeight="$aspect_h" \
        -useResolutionList=on \
        -resolutionList="${width}x${height}" \
        -virtualScreenHiDPI=off \
        -connected=on 2>/dev/null; then
        error "Failed to create virtual screen $index"
    fi
    sleep 3  # Give time for screen to be created and registered

    # Get the tag ID of the screen we just created (by name)
    local tag_id
    tag_id=$($CLI get -type=VirtualScreen -identifiers 2>/dev/null | \
        grep -E '"name"|"tagID" :' | \
        paste - - | \
        grep "$screen_name" | \
        awk -F'"' '{print $8}')

    if [ -z "$tag_id" ]; then
        warn "Could not get tag ID for $screen_name"
        return 1
    fi

    debug "Got tag ID: $tag_id"

    # Set color profile to Generic RGB to minimize colorsyncd CPU usage
    debug "Setting color profile to Generic RGB"
    $CLI set -tagID="$tag_id" -colorProfileURL="$GENERIC_RGB_PROFILE" 2>/dev/null || true

    # Suspend image adjustments to reduce GPU processing overhead
    debug "Suspending image adjustments"
    $CLI set -tagID="$tag_id" -suspendImageAdjustments=on 2>/dev/null || true
    sleep 0.5

    # Check initial state after creation
    local initial_pos initial_res
    initial_pos=$(get_display_position_by_tag "$tag_id")
    initial_res=$(get_display_resolution_by_tag "$tag_id")
    debug "Initial state after creation: pos=$initial_pos res=$initial_res"

    # Set resolution
    local mode
    mode=$(find_resolution_mode "$tag_id" "$width" "$height")
    if [ -n "$mode" ]; then
        debug "Setting resolution mode $mode for ${width}x${height}"
        $CLI set -tagID="$tag_id" -displayModeNumber="$mode" 2>/dev/null || true
        sleep 1

        # Verify resolution
        local after_res_pos after_res_res
        after_res_pos=$(get_display_position_by_tag "$tag_id")
        after_res_res=$(get_display_resolution_by_tag "$tag_id")
        debug "After resolution change: pos=$after_res_pos res=$after_res_res"
    else
        warn "Could not find mode for ${width}x${height}"
    fi

    # Position the screen
    debug "Setting position to ${target_x}x${target_y}"
    $CLI set -tagID="$tag_id" -placement="${target_x}x${target_y}" 2>/dev/null || true
    sleep 1

    # Verify final state
    local final_pos final_res
    final_pos=$(get_display_position_by_tag "$tag_id")
    final_res=$(get_display_resolution_by_tag "$tag_id")
    debug "Final state: pos=$final_pos res=$final_res"

    # Check if position matches target
    local expected_pos="${target_x}x${target_y}"
    if [ "$final_pos" != "$expected_pos" ]; then
        warn "Position mismatch! Expected $expected_pos but got $final_pos"
    fi
}

create_virtual_screens_diagonally() {
    local size=$1
    local count=$2
    local anchor_x=$3
    local anchor_y=$4

    log "Creating $count virtual screens (${size}x${size} each) diagonally..."

    # Generate a unique timestamp for this run to avoid name collisions
    local timestamp
    timestamp=$(date +%s)
    debug "Using timestamp: $timestamp"

    # IMPORTANT: Create screens from CLOSEST TO ANCHOR first, working outward
    # This is because macOS auto-repositions displays to keep them touching.
    # By creating the closest screen first, it attaches to the anchor.
    # Then each subsequent screen attaches to the previous one.
    #
    # Screen closest to anchor (VN) is at (anchor_x - size, anchor_y - size)
    # Next screen (VN-1) is at (anchor_x - 2*size, anchor_y - 2*size)
    # ...
    # Furthest screen (V1) is at (anchor_x - count*size, anchor_y - count*size)

    local i
    for i in $(seq "$count" -1 1); do
        # Calculate position: screen $i from the end is at offset (count - i + 1) from anchor
        # But we're creating from closest to anchor first
        # So we create screen $count first at offset 1, then $count-1 at offset 2, etc.
        local offset=$((count - i + 1))
        local pos_x=$((anchor_x - offset * size))
        local pos_y=$((anchor_y - offset * size))

        debug "Creating screen $i (offset from anchor: $offset) at ($pos_x, $pos_y)"
        create_and_position_virtual_screen "$i" "$size" "$size" "$pos_x" "$pos_y" "$timestamp"

        # Log state of ALL displays after each screen is created
        log "State after creating screen $i:"
        log_all_display_states
    done

    log "Created and positioned $count virtual screens"
}

create_virtual_screens_from_list() {
    local dimensions_str=$1
    local anchor_x=$2
    local anchor_y=$3

    # Parse the dimensions string into arrays
    # Format: "h1,w1,h2,w2,h3,w3,..."
    IFS=',' read -ra dims <<< "$dimensions_str"
    local num_values=${#dims[@]}

    if [ $((num_values % 2)) -ne 0 ]; then
        error "Dimensions list must have even number of values (height,width pairs)"
    fi

    local count=$((num_values / 2))
    log "Creating $count virtual screens with custom dimensions diagonally..."

    # Build arrays of heights and widths
    local heights=()
    local widths=()
    local i
    for ((i=0; i<num_values; i+=2)); do
        heights+=("${dims[i]}")
        widths+=("${dims[i+1]}")
    done

    # Generate a unique timestamp for this run
    local timestamp
    timestamp=$(date +%s)
    debug "Using timestamp: $timestamp"

    # IMPORTANT: Create screens from CLOSEST TO ANCHOR first, working outward
    # With variable dimensions, we need to track cumulative offsets
    #
    # Screen N (closest to anchor): bottom-right at anchor, top-left at (ax - w_N, ay - h_N)
    # Screen N-1: bottom-right at screen N's top-left, top-left at (ax - w_N - w_{N-1}, ay - h_N - h_{N-1})
    # etc.

    # First, calculate cumulative offsets from anchor for each screen
    # cumulative_x[i] = sum of widths from screen i+1 to screen N
    # cumulative_y[i] = sum of heights from screen i+1 to screen N
    local cumulative_x=()
    local cumulative_y=()
    local sum_x=0
    local sum_y=0

    # Build cumulative sums from the last screen (closest to anchor) backwards
    for ((i=count-1; i>=0; i--)); do
        sum_x=$((sum_x + widths[i]))
        sum_y=$((sum_y + heights[i]))
        cumulative_x[$i]=$sum_x
        cumulative_y[$i]=$sum_y
    done

    # Create screens from closest to anchor (screen N) to furthest (screen 1)
    for ((i=count-1; i>=0; i--)); do
        local screen_num=$((i + 1))
        local width=${widths[i]}
        local height=${heights[i]}
        local pos_x=$((anchor_x - cumulative_x[i]))
        local pos_y=$((anchor_y - cumulative_y[i]))

        debug "Creating screen $screen_num (${height}h x ${width}w) at ($pos_x, $pos_y)"
        create_and_position_virtual_screen "$screen_num" "$width" "$height" "$pos_x" "$pos_y" "$timestamp"

        # Log state of ALL displays after each screen is created
        log "State after creating screen $screen_num:"
        log_all_display_states
    done

    log "Created and positioned $count virtual screens"
}

# ============================================================================
# Window Management Functions
# ============================================================================

move_all_windows_to_main_display() {
    log "Moving all windows to main display..."

    if [ -f "$SCRIPT_DIR/move-windows-to-main.scpt" ]; then
        if ! osascript "$SCRIPT_DIR/move-windows-to-main.scpt" 2>/dev/null; then
            warn "Failed to move some windows"
        fi
    else
        warn "Window move script not found, skipping"
    fi
}

# ============================================================================
# Main Entry Point
# ============================================================================

main() {
    local size=$DEFAULT_SIZE
    local count=$DEFAULT_COUNT
    local dimensions_list=""
    local use_list=false

    # Parse command line arguments
    while getopts "s:n:l:h" opt; do
        case $opt in
            s) size=$OPTARG ;;
            n) count=$OPTARG ;;
            l) dimensions_list=$OPTARG; use_list=true ;;
            h) usage ;;
            ?) usage ;;
        esac
    done

    # Validate inputs
    if [ "$use_list" = true ]; then
        # Empty list means no virtual screens
        if [ -z "$dimensions_list" ]; then
            count=0
        else
            # Check that all values are positive integers
            IFS=',' read -ra dims <<< "$dimensions_list"
            local num_values=${#dims[@]}
            if [ $((num_values % 2)) -ne 0 ]; then
                error "Dimensions list must have even number of values (height,width pairs)"
            fi
            if [ "$num_values" -lt 2 ]; then
                error "Dimensions list must have at least one height,width pair"
            fi
            for val in "${dims[@]}"; do
                if ! [[ "$val" =~ ^[0-9]+$ ]] || [ "$val" -lt 100 ]; then
                    error "All dimensions must be positive integers >= 100, got: $val"
                fi
            done
            count=$((num_values / 2))
        fi
    else
        # Validate size and count
        if ! [[ "$size" =~ ^[0-9]+$ ]] || [ "$size" -lt 100 ]; then
            error "Size must be a positive integer >= 100"
        fi
        if ! [[ "$count" =~ ^[0-9]+$ ]]; then
            error "Count must be a non-negative integer"
        fi
    fi

    # Ensure BetterDisplay is running
    ensure_betterdisplay_running

    # Check prerequisites
    check_prerequisites

    # Detect the external monitor. If it's not connected, fall back to
    # laptop-only mode with the built-in display as the anchor.
    # EXTERNAL_CONNECTED is intentionally global so log_all_display_states sees it.
    if external_monitor_connected; then
        EXTERNAL_CONNECTED=true
    else
        EXTERNAL_CONNECTED=false
        warn "External monitor '$EXTERNAL_MONITOR_NAME' not connected — using laptop-only mode (built-in display as anchor)"
    fi

    # Start
    echo ""
    echo "Applying display arrangement..."
    if [ "$count" -eq 0 ]; then
        echo "  Configuration: No virtual screens (reset mode)"
    elif [ "$use_list" = true ]; then
        echo "  Configuration: $count virtual screens with custom dimensions"
        echo "  Dimensions: $dimensions_list"
    else
        echo "  Configuration: ${count}x virtual screens at ${size}x${size}"
    fi
    if [ "$EXTERNAL_CONNECTED" = true ]; then
        echo "  Mode: external monitor connected (anchor: $EXTERNAL_MONITOR_NAME)"
    else
        echo "  Mode: laptop-only (anchor: $BUILTIN_DISPLAY_NAME)"
    fi
    echo ""

    # Log initial state
    log "Initial display state:"
    log_all_display_states

    # Step 1: Delete any existing virtual screens
    clear_all_virtual_screens

    # Step 2: Determine the anchor display position (we never move the anchor).
    #   external monitor if connected, otherwise the built-in display.
    local anchor_pos anchor_x anchor_y
    if [ "$EXTERNAL_CONNECTED" = true ]; then
        log "Getting external monitor position (anchor)..."
        anchor_pos=$(get_external_monitor_position)
        anchor_x=$(echo "$anchor_pos" | awk '{print $1}')
        anchor_y=$(echo "$anchor_pos" | awk '{print $2}')
        log "External monitor (anchor) at ($anchor_x, $anchor_y)"

        # Step 3: Set external monitor resolution (but don't move it)
        set_external_monitor_resolution

        # Step 4: Position built-in display centered below external (before creating virtual screens)
        position_builtin_display_centered_below_anchor "$anchor_x" "$anchor_y"
    else
        log "Getting built-in display position (anchor)..."
        anchor_pos=$(get_builtin_display_position)
        anchor_x=$(echo "$anchor_pos" | awk '{print $1}')
        anchor_y=$(echo "$anchor_pos" | awk '{print $2}')
        log "Built-in display (anchor) at ($anchor_x, $anchor_y)"
        # Laptop-only: the built-in IS the anchor, so we leave its resolution and
        # position untouched. Virtual screens will chain to its top-left corner.
    fi

    # Log state before creating virtual screens
    log "State before creating virtual screens:"
    log_all_display_states

    # Step 5: Create virtual screens ONE AT A TIME, positioning each before creating the next
    if [ "$count" -eq 0 ]; then
        log "No virtual screens to create (count=0)"
    elif [ "$use_list" = true ]; then
        create_virtual_screens_from_list "$dimensions_list" "$anchor_x" "$anchor_y"
    else
        create_virtual_screens_diagonally "$size" "$count" "$anchor_x" "$anchor_y"
    fi

    # Step 6: Set the anchor as main display LAST (external if connected,
    # otherwise the built-in in laptop-only mode)
    if [ "$EXTERNAL_CONNECTED" = true ]; then
        set_main_display
    else
        set_builtin_as_main
    fi

    # Step 7: Move windows to main display
    move_all_windows_to_main_display

    # Final state
    echo ""
    log "=== FINAL DISPLAY STATE ==="
    log_all_display_states

    # Summary
    echo ""
    echo "Display arrangement complete!"
    echo "  Expected positions:"
    if [ "$EXTERNAL_CONNECTED" = true ]; then
        local builtin_x=$((anchor_x + (EXTERNAL_WIDTH - BUILTIN_WIDTH) / 2))
        local builtin_y=$((anchor_y + EXTERNAL_HEIGHT))
        echo "    External monitor (anchor): ($anchor_x, $anchor_y)"
        echo "    Built-in display: ($builtin_x, $builtin_y)"
    else
        echo "    Built-in display (anchor): ($anchor_x, $anchor_y)"
        echo "    External monitor: not connected (laptop-only mode)"
    fi

    if [ "$count" -eq 0 ]; then
        echo "    (No virtual screens)"
    elif [ "$use_list" = true ]; then
        # Calculate cumulative offsets for the list mode
        IFS=',' read -ra dims <<< "$dimensions_list"
        local sum_x=0
        local sum_y=0
        local i
        for ((i=0; i<${#dims[@]}; i+=2)); do
            sum_y=$((sum_y + dims[i]))
            sum_x=$((sum_x + dims[i+1]))
        done
        echo "    First virtual screen (V1): ($((anchor_x - sum_x)), $((anchor_y - sum_y)))"
        echo "    Last virtual screen (V$count): ($((anchor_x - dims[count*2-1])), $((anchor_y - dims[(count-1)*2])))"
    else
        local first_virtual_x=$((anchor_x - count * size))
        local first_virtual_y=$((anchor_y - count * size))
        echo "    First virtual screen: ($first_virtual_x, $first_virtual_y)"
        echo "    Last virtual screen: ($((anchor_x - size)), $((anchor_y - size)))"
    fi
    echo ""
}

main "$@"
