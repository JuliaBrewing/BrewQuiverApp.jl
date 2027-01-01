# The inspector: the selected node or arrow, in sections; the amount of a lot and the fields of an
# arrow are text fields (Enter applies, Esc gives the old text back).

"""
`text` shortened to fit `max_px`, with an ellipsis in place of what is dropped. A label does not shorten
itself and nothing clips it, so a value longer than its column draws over its neighbour.
"""
function fit_text(ui::UIContext, text::String, max_px::Float32; mono::Bool = false)::String
    max_px <= 0.0f0 && return text
    px = density_metrics(ui).body_font
    measure_text_width(ui.atlas, text, px; mono = mono) <= max_px && return text
    n = lastindex(text)
    while n > 0
        cut = string(SubString(text, 1, n), "…")        # a String: Strata's text takes no SubString
        measure_text_width(ui.atlas, cut, px; mono = mono) <= max_px && return cut
        n = prevind(text, n)
    end
    return "…"
end

"A row of the inspector: the name at the left, the value at the right."
function kv_row!(ui::UIContext, k::String, v::String)::Nothing
    begin_hstack!(ui; gap = 6.0f0)
    ui_label!(ui, k; color = ui.theme.text_muted, weight = 1.0f0)
    ui_label!(ui, v; mono = true)
    end_container!(ui)
    return nothing
end

"A section of rows, drawn only when it has some."
function kv_section!(ui::UIContext, id::String, title::String, rows::Vector{KV})::Nothing
    isempty(rows) && return nothing
    if begin_section!(ui, widget_id(id), title; default_open = true)
        for r in rows
            kv_row!(ui, r.key, r.value)
        end
        end_section!(ui)
    end
    return nothing
end

edit_id(i::Int) = widget_id(string("edit_", i))

"Whether a text field of the inspector or of the picker has the keyboard."
function typing(ui::UIContext, st::AppState)::Bool
    # a window over the main one has the keyboard
    (st.dialog.is_open || st.confirm_action !== :none || !isempty(st.import_names) || st.solve_open ||
     st.prefs_open || st.help_open) && return true
    f = ui.focus.focused_id
    f == WIDGET_ID_NONE && return false
    (st.picker_open || st.style_open) && return true
    for i in eachindex(st.edit_bufs)
        f == edit_id(i) && return true
    end
    return false
end

"Gives each field of the inspector a buffer with the text of the model, unless it is being typed in."
function sync_edit_buffers!(ui::UIContext, st::AppState, d::DetailInfo)::Nothing
    item = string(d.kind, d.title, d.subtitle)
    n = length(d.edits)
    fresh = item != st.edit_item || length(st.edit_bufs) != n
    if fresh
        st.edit_item = item
        st.edit_bufs = TextBuffer[TextBuffer(e.text) for e in d.edits]
        st.edit_texts = String[e.text for e in d.edits]
        return nothing
    end
    for i in 1:n
        ui.focus.focused_id == edit_id(i) && continue
        if st.edit_texts[i] != d.edits[i].text || text_buffer_string(st.edit_bufs[i]) != st.edit_texts[i]
            st.edit_bufs[i] = TextBuffer(d.edits[i].text)
            st.edit_texts[i] = d.edits[i].text
        end
    end
    return nothing
end

function edit_rows!(ui::UIContext, st::AppState, d::DetailInfo)::Nothing
    isempty(d.edits) && return nothing
    sync_edit_buffers!(ui, st, d)
    if begin_section!(ui, widget_id("sec_edit"), d.kind == DETAIL_NODE ? "Lot" : "Arrow"; default_open = true)
        for (i, e) in enumerate(d.edits)
            begin_hstack!(ui; gap = 6.0f0)
            ui_label!(ui, e.label; color = ui.theme.text_muted, weight = 1.0f0)
            ui_text_input!(ui, edit_id(i), st.edit_bufs[i]; width = 130.0f0, height = 26.0f0, text_align = TEXT_END)
            end_container!(ui)
            if ui.focus.focused_id == edit_id(i)
                if ui.input.last_key == KEY_RETURN
                    commit_field!(st, e.name, text_buffer_string(st.edit_bufs[i]))
                    ui.input.last_key = Int32(0)
                elseif ui.input.last_key == KEY_ESCAPE
                    st.edit_bufs[i] = TextBuffer(e.text)
                    ui.input.last_key = Int32(0)
                end
            end
        end
        if !isempty(d.ingredient)
            # the name on its own, with no title beside it: the button under it says what it is, and a
            # name as long as "East Kent Goldings" leaves a title nowhere to go in a column this narrow
            ui_label!(ui, fit_text(ui, d.ingredient, HEADING_WIDTH - 8.0f0; mono = true); mono = true)
            if ui_button!(ui, widget_id("change_ingredient"), "Change the ingredient…"; height = 26.0f0,
                          variant = VARIANT_SECONDARY)
                open_picker!(st, true)
            end
        end
        end_section!(ui)
    end
    return nothing
end

function inspector_view!(ui::UIContext, st::AppState)::Nothing
    d = st.model.detail
    if d.kind == DETAIL_NONE
        ui_label!(ui, "Nothing selected"; color = ui.theme.text_muted)
        return nothing
    end
    ui_label!(ui, d.title; bold = true, size_px = 20.0f0)
    ui_label!(ui, d.subtitle; color = ui.theme.text_muted)
    for w in d.warnings
        ui_label!(ui, string("⚠ ", w); color = ui.theme.danger)
    end
    edit_rows!(ui, st, d)
    if d.kind == DETAIL_NODE
        kv_section!(ui, "sec_results", "Results", d.results)
        kv_section!(ui, "sec_in", "Arrows in", d.incoming)
        kv_section!(ui, "sec_out", "Arrows out", d.outgoing)
        kv_section!(ui, "sec_contents", "Contents", d.contents)
    else
        kv_section!(ui, "sec_arrow", "Effect", d.results)
    end
    return nothing
end

# ---- the inspector at the foot of the window --------------------------------------------------------

const ART_ID = widget_id("art_canvas")
const ART_WIDTH = 120.0f0            # the still life of what a lot holds
const HEADING_WIDTH = 250.0f0        # the column of the title, the warnings and what can be typed
const INSPECTOR_HEIGHT = 170.0f0

"The canvas of the inspector: a still life of what the selected lot holds (ingredient_art.jl)."
function art_view!(list::DrawList, ui::UIContext, st::AppState, id::WidgetID)::Nothing
    r, _ = begin_canvas!(ui, list, id)
    if r.w > 0.0f0
        draw!(list, r, Fill(ui.theme.bg))
        d = st.model.detail
        ingredient_art!(list, d.art, d.art_color, Rect(r.x + 4.0f0, r.y + 6.0f0, r.w - 8.0f0, r.h - 12.0f0))
    end
    end_canvas!(ui, list)
    return nothing
end

"One column of the inspector: a heading over its rows, which scroll on their own when there are too many."
function detail_column!(ui::UIContext, id::String, title::String, rows::Vector{KV})::Nothing
    isempty(rows) && return nothing
    begin_vstack!(ui; gap = 2.0f0, weight = 1.0f0)
    ui_label!(ui, title; size_px = 11.0f0, bold = true, color = ui.theme.text_muted)
    begin_scroll!(ui, widget_id(id); weight = 1.0f0)
    for r in rows
        kv_row!(ui, r.key, r.value)
    end
    end_scroll!(ui)
    end_container!(ui)
    return nothing
end

"The arrows in and out, in one column: each list is short, and together they say where the node sits."
function arrows_column!(ui::UIContext, d::DetailInfo)::Nothing
    (isempty(d.incoming) && isempty(d.outgoing)) && return nothing
    begin_vstack!(ui; gap = 2.0f0, weight = 1.0f0)
    ui_label!(ui, "ARROWS"; size_px = 11.0f0, bold = true, color = ui.theme.text_muted)
    begin_scroll!(ui, widget_id("insp_arrows"); weight = 1.0f0)
    for r in d.incoming
        kv_row!(ui, r.key, r.value)
    end
    for r in d.outgoing
        kv_row!(ui, r.key, r.value)
    end
    end_scroll!(ui)
    end_container!(ui)
    return nothing
end

"""
The inspector at the foot of the window: what is selected, spread across the width — a still life of what a
lot holds, then its name and what can be typed, then its results, its arrows and its contents, each a column
of its own. It is always there, so there is nothing to open.
"""
function inspector_panel!(ui::UIContext, st::AppState)::Nothing
    d = st.model.detail
    ui_label!(ui, "INSPECTOR"; size_px = 11.0f0, color = ui.theme.text_muted, bold = true)
    begin_hstack!(ui; gap = 16.0f0, height = INSPECTOR_HEIGHT, padding = Edges(0.0f0, 10.0f0, 6.0f0, 10.0f0))
    if d.kind == DETAIL_NONE
        ui_label!(ui, "Nothing selected: pick a lot, a vessel or an arrow."; color = ui.theme.text_muted)
        ui_spacer!(ui; weight = 1.0f0)
        end_container!(ui)
        return nothing
    end
    # only a lot has a still life; a stage, a product or an arrow gives the room back to its text
    d.art == ART_NONE || ui_canvas!(ui, ART_ID; width = ART_WIDTH, weight = 0.0f0)
    begin_vstack!(ui; gap = 2.0f0, width = HEADING_WIDTH, weight = 0.0f0)
    ui_label!(ui, d.title; bold = true, size_px = 19.0f0)
    ui_label!(ui, d.subtitle; color = ui.theme.text_muted)
    for w in d.warnings
        ui_label!(ui, string("⚠ ", w); color = ui.theme.danger, size_px = 12.0f0)
    end
    edit_rows!(ui, st, d)
    ui_spacer!(ui; weight = 1.0f0)
    end_container!(ui)
    if d.kind == DETAIL_NODE
        detail_column!(ui, "insp_results", "RESULTS", d.results)
        arrows_column!(ui, d)
        detail_column!(ui, "insp_contents", "CONTENTS", d.contents)
    else
        detail_column!(ui, "insp_effect", "EFFECT", d.results)
    end
    ui_spacer!(ui; weight = 1.0f0)
    end_container!(ui)
    return nothing
end
