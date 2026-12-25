# The ingredient picker: a popover with a search field over the catalog of the session (the starter
# library and what the user added), to add a lot or to change the ingredient of the selected one.

const KEY_N = Int32('n')
const KEY_Q = Int32('q')
const PICKER_FIELD = widget_id("picker_search")

function picker_view!(ui::UIContext, st::AppState)::Nothing
    st.picker_open || return nothing
    # below the button that opened it
    anchor = widget_rect(ui, widget_id(st.picker_change ? "change_ingredient" : "tb_add"))
    if !begin_popover!(ui, widget_id("picker"), anchor, true; width = 384.0f0, height = 400.0f0)
        st.picker_open = false                      # dismissed: Escape, or a click outside
        return nothing
    end
    ui_label!(ui, st.picker_change ? "Change the ingredient" : "Add a lot"; bold = true)
    ui.focus.focused_id == PICKER_FIELD || (ui.focus.requested_focus = PICKER_FIELD)
    ui_text_input!(ui, PICKER_FIELD, st.picker_buf; placeholder = "Search the ingredients",
                   width = 356.0f0, height = 30.0f0)
    q = text_buffer_string(st.picker_buf)
    if q != st.picker_query
        st.picker_query = q
        st.picker_hits = ingredient_hits(st, q)
    end
    begin_scroll!(ui, widget_id("picker_list"); weight = 1.0f0)
    chosen = ""
    for (i, name) in enumerate(st.picker_hits)
        ui_button!(ui, widget_id(string("pick_", i)), name; variant = VARIANT_SECONDARY, height = 26.0f0,
                   weight = 1.0f0) && (chosen = name)
    end
    isempty(st.picker_hits) && ui_label!(ui, "No ingredient matches."; color = with_alpha(ui.theme.text, 0x99))
    end_scroll!(ui)
    # Enter takes the first hit
    if isempty(chosen) && ui.input.last_key == KEY_RETURN && !isempty(st.picker_hits)
        chosen = st.picker_hits[1]
    end
    begin_hstack!(ui; gap = 8.0f0, height = 34.0f0)
    if !st.picker_change
        ui_button!(ui, widget_id("pick_water"), "Water"; height = 30.0f0) && (add_water!(st); st.picker_open = false)
        ui_button!(ui, widget_id("pick_stage"), "Empty stage"; height = 30.0f0) && (add_stage!(st); st.picker_open = false)
    end
    ui_spacer!(ui; weight = 1.0f0)
    ui_button!(ui, widget_id("pick_cancel"), "Cancel"; height = 30.0f0) && (st.picker_open = false)
    end_container!(ui)
    end_popover!(ui)
    if !isempty(chosen)
        st.picker_change ? change_ingredient!(st, chosen) : add_lot!(st, chosen)
        st.picker_open = false
    end
    return nothing
end
