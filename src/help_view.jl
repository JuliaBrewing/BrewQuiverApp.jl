# The Help menu: the keyboard shortcuts.

const SHORTCUTS = Pair{String, String}[
    "Ctrl+O" => "Open a quiver",
    "Ctrl+S" => "Save",
    "Ctrl+Shift+S" => "Save as",
    "Ctrl+Q" => "Quit",
    "Ctrl+Z" => "Undo",
    "Ctrl+Y, Ctrl+Shift+Z" => "Redo",
    "Ctrl+N" => "Add a lot",
    "Delete, Backspace" => "Delete the selected node or arrow",
    "Enter, Esc (in a field)" => "Apply the value, give the old one back",
    "Esc" => "Drop a drag, or clear the selection",
    "+, -, 0" => "Zoom in, zoom out, fit the graph",
    "Ctrl+," => "Preferences"]

const KEY_F1 = Int32(1073741882)      # (SDL: scancode 58 with the scancode bit; Strata exports F12 only)
const HELP_ID = widget_id("shortcuts_window")

function help_view!(ui::UIContext, st::AppState)::Nothing
    st.help_open || return nothing
    if begin_modal!(ui, HELP_ID, "Keyboard shortcuts"; width = 480.0f0, height = 440.0f0)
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
    ui_spacer!(ui; weight = 1.0f0)
    begin_hstack!(ui; gap = 8.0f0, height = 34.0f0)
    ui_spacer!(ui; weight = 1.0f0)
    ui_button!(ui, widget_id("help_close"), "Close"; min_w = 90.0f0, height = 32.0f0) && (st.help_open = false)
    end_container!(ui)
    end_modal!(ui)
    return nothing
end
