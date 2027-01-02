# The Help menu: the keyboard shortcuts, and what the mouse does that a key cannot.

const SHORTCUTS = Pair{String, String}[
    "Ctrl+O" => "Open a quiver",
    "Ctrl+S" => "Save",
    "Ctrl+Shift+S" => "Save as",
    "Ctrl+Q" => "Quit",
    "Ctrl+Z" => "Undo",
    "Ctrl+Y, Ctrl+Shift+Z" => "Redo",
    "Ctrl+N" => "Add a lot",
    "Delete, Backspace" => "Delete the selected node or arrow",
    "Enter, Esc" => "In a field: apply the value, or give the old one back",
    "Esc" => "Drop a drag, or clear the selection",
    "+, -, 0" => "Zoom in, zoom out, fit the graph",
    "Ctrl+," => "Preferences"]

"What the mouse does in the quiver and on the Timeline: the gestures a menu does not show."
const GESTURES = Pair{String, String}[
    "Drag the green dot" => "Draw an arrow from the selected card to another",
    "Ctrl+click a card" => "Join the selected card to the one clicked",
    "Add lot, with a vessel chosen" => "The new lot pours into that vessel",
    "Click a quantity or where it goes" => "Change it from the Lots table",
    "Drag across the times" => "Frame part of the Timeline",
    "Wheel over the Timeline" => "Open that part out, or close it up"]

const KEY_F1 = Int32(1073741882)      # (SDL: scancode 58 with the scancode bit; Strata exports F12 only)
const HELP_ID = widget_id("shortcuts_window")

function help_view!(ui::UIContext, st::AppState)::Nothing
    st.help_open || return nothing
    if begin_modal!(ui, HELP_ID, "Keyboard shortcuts"; width = 560.0f0, height = 620.0f0)
        st.help_open = false
        end_modal!(ui)
        return nothing
    end
    for (k, what) in SHORTCUTS
        begin_hstack!(ui; gap = 8.0f0)
        ui_label!(ui, k; mono = true, weight = 1.0f0)
        ui_label!(ui, what)
        end_container!(ui)
    end
    ui_separator!(ui)
    ui_label!(ui, "With the mouse"; bold = true)
    for (k, what) in GESTURES
        begin_hstack!(ui; gap = 8.0f0)
        ui_label!(ui, k; mono = true, weight = 1.0f0, size_px = 11.5f0)
        ui_label!(ui, what; size_px = 11.5f0)
        end_container!(ui)
    end
    ui_spacer!(ui; weight = 1.0f0)
    begin_hstack!(ui; gap = 8.0f0, height = 34.0f0)
    ui_spacer!(ui; weight = 1.0f0)
    ui_button!(ui, widget_id("help_close"), "Close"; min_w = 90.0f0, height = 32.0f0) && (st.help_open = false)
    end_container!(ui)
    end_modal!(ui)
    return nothing
end
