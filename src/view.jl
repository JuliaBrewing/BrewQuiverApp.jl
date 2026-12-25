# The views: the frame, a function of the state, drawn with Strata into a `DrawList`.

const GRAPH_ID = widget_id("graph")

function status_view!(ui::UIContext, s::StatusInfo)::Nothing
    begin_status_bar!(ui)
    ui_status_item!(ui, s.brewed ? "Brewed" : "Does not brew")
    ui_status_item!(ui, string(s.node_count, " nodes, ", s.arrow_count, " arrows"))
    ui_status_item!(ui, string("⚠ ", s.warning_count, " warnings"))
    ui_status_item!(ui, string("✱ ", s.changed_count, " changed"))
    isempty(s.undo) || ui_status_item!(ui, string("Undo: ", s.undo))
    ui_status_item!(ui, s.dirty ? "unsaved changes" : "saved")
    end_status_bar!(ui)
    return nothing
end

"The graph rectangle of the last frame, for the buttons that zoom. Zero before the first frame."
graph_rect(ui::UIContext)::Rect = widget_rect(ui, GRAPH_ID)

function toolbar_view!(ui::UIContext, st::AppState)::Nothing
    r = graph_rect(ui)
    begin_hstack!(ui; gap = 4.0f0, padding = Edges(6.0f0, 8.0f0, 6.0f0, 8.0f0), height = 46.0f0)
    ui_icon_button!(ui, widget_id("tb_zoom_in"), ICON_ZOOM_IN, "Zoom in") && zoom_by!(st, r, ZOOM_STEP)
    ui_icon_button!(ui, widget_id("tb_zoom_out"), ICON_ZOOM_OUT, "Zoom out") && zoom_by!(st, r, 1.0f0 / ZOOM_STEP)
    ui_icon_button!(ui, widget_id("tb_fit"), ICON_EXPAND, "Fit") && fit!(st, r)
    ui_label!(ui, string("  ", isempty(st.model.status.file) ? "no quiver open" : st.model.status.file);
              weight = 1.0f0)
    end_container!(ui)
    return nothing
end

function menu_view!(ui::UIContext, st::AppState)::Nothing
    r = graph_rect(ui)
    begin_menu_bar!(ui)
    if begin_menu!(ui, widget_id("menu_view"), "View")
        ui_menu_item!(ui, widget_id("mi_zoom_in"), "Zoom in"; shortcut = "+") && zoom_by!(st, r, ZOOM_STEP)
        ui_menu_item!(ui, widget_id("mi_zoom_out"), "Zoom out"; shortcut = "-") && zoom_by!(st, r, 1.0f0 / ZOOM_STEP)
        ui_menu_item!(ui, widget_id("mi_fit"), "Fit to window"; shortcut = "0") && fit!(st, r)
        end_menu!(ui)
    end
    end_menu_bar!(ui)
    return nothing
end

"The keys: + and - zoom, 0 fits, Escape clears the selection."
function keys!(ui::UIContext, st::AppState)::Nothing
    k = ui.input.last_key
    k == Int32(0) && return nothing
    r = graph_rect(ui)
    if k == Int32('+') || k == Int32('=')
        zoom_by!(st, r, ZOOM_STEP)
    elseif k == Int32('-')
        zoom_by!(st, r, 1.0f0 / ZOOM_STEP)
    elseif k == Int32('0')
        fit!(st, r)
    elseif k == KEY_ESCAPE
        select_node!(st, 0)
    end
    return nothing
end

"""
    render!(list, state, ui, width, height, metrics)

Draws one frame of the application: the menu bar and the toolbar, the graph with the table of
the vessels under it, the inspector, and the status bar. What the user selects in the graph or in
the table is selected in the session and shows in both.
"""
function render!(list::DrawList, st::AppState, ui::UIContext, w::Float32, h::Float32,
                 metrics::AppMetrics)
    reset!(list)
    set_density!(ui, DENSITY_COMPACT)
    begin_frame!(ui, Rect(0.0f0, 0.0f0, w, h), 0.016f0)
    keys!(ui, st)
    begin_vstack!(ui; gap = 0.0f0, weight = 1.0f0)
    menu_view!(ui, st)
    toolbar_view!(ui, st)
    begin_hstack!(ui; gap = 0.0f0, weight = 1.0f0)
    begin_vstack!(ui; gap = 0.0f0, weight = 1.0f0)
    ui_canvas!(ui, GRAPH_ID; weight = 1.0f0)
    ui_tab_bar!(ui, widget_id("dock_tabs"), Int32(1), ["Vessels"]; height = 32.0f0)
    table_view!(ui, st)
    end_container!(ui)
    begin_panel!(ui, "Inspector"; width = 330.0f0)
    begin_scroll!(ui, widget_id("inspector_scroll"); weight = 1.0f0)
    inspector_view!(ui, st.model.detail)
    end_scroll!(ui)
    end_container!(ui)
    end_container!(ui)
    status_view!(ui, st.model.status)
    end_container!(ui)
    end_base!(ui, list)
    graph_view!(list, ui, st, GRAPH_ID)
    end_overlays!(ui, list)
    return nothing
end
