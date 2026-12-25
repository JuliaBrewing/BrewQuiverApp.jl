# The History tab: the steps of the history of the session, newest first. A step undone (that Redo
# would redo) is dimmed; the one the file was saved at is marked.

function history_view!(ui::UIContext, h::Vector{HistoryInfo})::Nothing
    begin_scroll!(ui, widget_id("history_scroll"); height = 290.0f0, weight = 0.0f0)
    if isempty(h)
        ui_label!(ui, "Nothing has been edited."; color = with_alpha(ui.theme.text, 0x99))
    end
    for k in length(h):-1:1
        e = h[k]
        text = string(e.done ? "" : "(undone)  ", e.description, e.saved ? "   — saved here" : "")
        ui_label!(ui, text; color = e.done ? ui.theme.text : with_alpha(ui.theme.text, 0x70))
    end
    end_scroll!(ui)
    return nothing
end
