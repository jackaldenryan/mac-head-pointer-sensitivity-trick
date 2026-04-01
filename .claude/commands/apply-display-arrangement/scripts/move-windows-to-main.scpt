-- Move all windows to the top-left corner of the main display
-- Simple and robust - just repositions, doesn't resize

tell application "System Events"
    set allProcesses to every process whose background only is false
    repeat with proc in allProcesses
        try
            set procName to name of proc
            if procName is not in {"Dock", "SystemUIServer", "Control Center", "Notification Center"} then
                tell proc
                    repeat with win in windows
                        try
                            set position of win to {0, 25}
                        end try
                    end repeat
                end tell
            end if
        end try
    end repeat
end tell

return "Windows moved to main display"
