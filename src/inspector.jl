# The inspector: the selected node or arrow, in sections.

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

function inspector_view!(ui::UIContext, d::DetailInfo)::Nothing
    if d.kind == DETAIL_NONE
        ui_label!(ui, "Nothing selected"; color = with_alpha(ui.theme.text, 0x99))
        return nothing
    end
    ui_label!(ui, d.title; bold = true, size_px = 20.0f0)
    ui_label!(ui, d.subtitle; color = with_alpha(ui.theme.text, 0x99))
    for w in d.warnings
        ui_label!(ui, string("⚠ ", w); color = ui.theme.danger)
    end
    if d.kind == DETAIL_NODE
        kv_section!(ui, "sec_results", "Results", d.results)
        kv_section!(ui, "sec_in", "Arrows in", d.incoming)
        kv_section!(ui, "sec_out", "Arrows out", d.outgoing)
        kv_section!(ui, "sec_contents", "Contents", d.contents)
    else
        kv_section!(ui, "sec_arrow", "Arrow", d.results)
    end
    return nothing
end
