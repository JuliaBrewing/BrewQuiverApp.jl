# The inspector: the selected node or arrow, in sections; the amount of a lot and the fields of an
# arrow are text fields (Enter applies, Esc gives the old text back).

function kv_row!(ui::UIContext, k::String, v::String)::Nothing
    begin_hstack!(ui; gap = 6.0f0)
    ui_label!(ui, k; color = with_alpha(ui.theme.text, 0x99), weight = 1.0f0)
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
            ui_label!(ui, e.label; color = with_alpha(ui.theme.text, 0x99), weight = 1.0f0)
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
            kv_row!(ui, "Ingredient", d.ingredient)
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
        ui_label!(ui, "Nothing selected"; color = with_alpha(ui.theme.text, 0x99))
        return nothing
    end
    ui_label!(ui, d.title; bold = true, size_px = 20.0f0)
    ui_label!(ui, d.subtitle; color = with_alpha(ui.theme.text, 0x99))
    for w in d.warnings
        ui_label!(ui, string("⚠ ", w); color = ui.theme.danger)
    end
    edit_rows!(ui, st, d)
    sy = st.model.style
    if d.kind == DETAIL_NODE && sy.has_style && sy.product == d.title
        # a product with a style: the verdict, and the dials one click away
        ui_label!(ui, string("Style ", sy.style_id, " ", sy.style_name); bold = true)
        ui_label!(ui, sy.summary; color = sy.fits ? DIAL_GREEN : with_alpha(ui.theme.text, 0xd0))
        ui_button!(ui, widget_id("see_style"), "Show the dials"; height = 26.0f0,
                   variant = VARIANT_SECONDARY) && (st.tab = Int32(4))
    end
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
