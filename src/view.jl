# The views: the frame, a function of the state, drawn with Strata into a `DrawList`.

const GRAPH_ID = widget_id("graph")

function status_view!(ui::UIContext, s::StatusInfo, message::String)::Nothing
    begin_status_bar!(ui)
    isempty(message) || ui_status_item!(ui, string("✖ ", message))
    ui_status_item!(ui, s.brewed ? "Brewed" : "Does not brew")
    ui_status_item!(ui, string(s.node_count, " nodes, ", s.arrow_count, " arrows"))
    ui_status_item!(ui, string("⚠ ", s.warning_count, " warnings"))
    ui_status_item!(ui, string("✱ ", s.changed_count, " changed"))
    isempty(s.undo) || ui_status_item!(ui, string("Undo: ", s.undo))
    isempty(s.redo) || ui_status_item!(ui, string("Redo: ", s.redo))
    ui_status_item!(ui, s.dirty ? "unsaved changes" : "saved")
    end_status_bar!(ui)
    return nothing
end

"The graph rectangle of the last frame, for the buttons that zoom. Zero before the first frame."
graph_rect(ui::UIContext)::Rect = widget_rect(ui, GRAPH_ID)

function toolbar_view!(ui::UIContext, st::AppState)::Nothing
    r = graph_rect(ui)
    stat = st.model.status
    open_quiver = st.session !== nothing
    begin_hstack!(ui; gap = 4.0f0, padding = Edges(6.0f0, 8.0f0, 6.0f0, 8.0f0), height = 46.0f0)
    ui_icon_button!(ui, widget_id("tb_save"), ICON_SAVE, "Save"; disabled = !open_quiver || !stat.dirty) && save_file!(st)
    ui_separator!(ui; vertical = true)
    ui_icon_button!(ui, widget_id("tb_undo"), ICON_UNDO, "Undo"; disabled = isempty(stat.undo)) && undo_edit!(st)
    ui_icon_button!(ui, widget_id("tb_redo"), ICON_REDO, "Redo"; disabled = isempty(stat.redo)) && redo_edit!(st)
    ui_separator!(ui; vertical = true)
    ui_icon_button!(ui, widget_id("tb_add"), ICON_PLUS, "Add lot"; disabled = !open_quiver) && open_picker!(st, false)
    ui_icon_button!(ui, widget_id("tb_delete"), ICON_TRASH, "Delete";
                    disabled = !open_quiver || st.model.detail.kind == DETAIL_NONE) && delete_selection!(st)
    ui_icon_button!(ui, widget_id("tb_arrange"), ICON_GRID, "Arrange"; disabled = !open_quiver) && arrange!(st)
    ui_separator!(ui; vertical = true)
    ui_icon_button!(ui, widget_id("tb_zoom_in"), ICON_ZOOM_IN, "Zoom in") && zoom_by!(st, r, ZOOM_STEP)
    ui_icon_button!(ui, widget_id("tb_zoom_out"), ICON_ZOOM_OUT, "Zoom out") && zoom_by!(st, r, 1.0f0 / ZOOM_STEP)
    ui_icon_button!(ui, widget_id("tb_fit"), ICON_EXPAND, "Fit") && fit!(st, r)
    ui_label!(ui, string("  ", isempty(stat.file) ? "no quiver open" : stat.file, stat.dirty ? " •" : "");
              weight = 1.0f0)
    end_container!(ui)
    return nothing
end

function menu_view!(ui::UIContext, st::AppState)::Nothing
    r = graph_rect(ui)
    stat = st.model.status
    open_quiver = st.session !== nothing
    begin_menu_bar!(ui)
    if begin_menu!(ui, widget_id("menu_file"), "File")
        if begin_submenu!(ui, widget_id("mi_new"), "New from a template")
            for (i, t) in enumerate(TEMPLATES)
                ui_menu_item!(ui, widget_id(string("mi_template_", i)), first(t)) && request!(st, :new, first(t))
            end
            end_submenu!(ui)
        end
        ui_menu_item!(ui, widget_id("mi_open"), "Open…"; shortcut = "Ctrl+O") && request!(st, :open)
        ui_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_save"), "Save"; shortcut = "Ctrl+S", disabled = !open_quiver) && save_file!(st)
        ui_menu_item!(ui, widget_id("mi_save_as"), "Save as…"; shortcut = "Ctrl+Shift+S",
                      disabled = !open_quiver) && save_as_dialog!(st)
        ui_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_import"), "Import a BeerJSON recipe…") && request!(st, :import)
        ui_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_quit"), "Quit"; shortcut = "Ctrl+Q") && request!(st, :quit)
        end_menu!(ui)
    end
    if begin_menu!(ui, widget_id("menu_edit"), "Edit")
        ui_menu_item!(ui, widget_id("mi_undo"), isempty(stat.undo) ? "Undo" : string("Undo ", stat.undo);
                      shortcut = "Ctrl+Z", disabled = isempty(stat.undo)) && undo_edit!(st)
        ui_menu_item!(ui, widget_id("mi_redo"), isempty(stat.redo) ? "Redo" : string("Redo ", stat.redo);
                      shortcut = "Ctrl+Y", disabled = isempty(stat.redo)) && redo_edit!(st)
        ui_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_add"), "Add a lot…"; shortcut = "Ctrl+N") && open_picker!(st, false)
        ui_menu_item!(ui, widget_id("mi_water"), "Add water") && add_water!(st)
        ui_menu_item!(ui, widget_id("mi_stage"), "Add a stage") && add_stage!(st)
        ui_menu_item!(ui, widget_id("mi_delete"), "Delete"; shortcut = "Del",
                      disabled = st.model.detail.kind == DETAIL_NONE) && delete_selection!(st)
        ui_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_arrange"), "Arrange the nodes") && arrange!(st)
        ui_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_solve"), "Solve for a target…"; disabled = !open_quiver) && open_solve!(st)
        end_menu!(ui)
    end
    if begin_menu!(ui, widget_id("menu_view"), "View")
        ui_menu_item!(ui, widget_id("mi_prefs"), "Preferences…"; shortcut = "Ctrl+,") && (st.prefs_open = true)
        ui_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_zoom_in"), "Zoom in"; shortcut = "+") && zoom_by!(st, r, ZOOM_STEP)
        ui_menu_item!(ui, widget_id("mi_zoom_out"), "Zoom out"; shortcut = "-") && zoom_by!(st, r, 1.0f0 / ZOOM_STEP)
        ui_menu_item!(ui, widget_id("mi_fit"), "Fit to window"; shortcut = "0") && fit!(st, r)
        end_menu!(ui)
    end
    if begin_menu!(ui, widget_id("menu_help"), "Help")
        ui_menu_item!(ui, widget_id("mi_shortcuts"), "Keyboard shortcuts"; shortcut = "F1") && (st.help_open = true)
        end_menu!(ui)
    end
    end_menu_bar!(ui)
    return nothing
end

"""
The keys. Ctrl+S saves (Ctrl+Shift+S: as), Ctrl+O opens, Ctrl+Q quits, Ctrl+Z undoes, Ctrl+Y or Ctrl+Shift+Z redoes, Delete deletes the selection, Ctrl+N adds a lot;
+ and - zoom, 0 fits; Escape drops a drag in progress, else clears the selection. None of them while
a text field has the keyboard (Enter and Escape are the field's then).
"""
function keys!(ui::UIContext, st::AppState)::Nothing
    k = ui.input.last_key
    k == Int32(0) && return nothing
    typing(ui, st) && return nothing
    r = graph_rect(ui)
    ctrl = (ui.input.key_mod & MOD_CTRL) != UInt16(0)
    shift = (ui.input.key_mod & MOD_SHIFT) != UInt16(0)
    if ctrl && k == KEY_S
        shift ? save_as_dialog!(st) : save_file!(st)
    elseif ctrl && k == KEY_O
        request!(st, :open)
    elseif k == KEY_F1
        st.help_open = true
    elseif ctrl && k == Int32(',')
        st.prefs_open = true
    elseif ctrl && k == KEY_Q
        request!(st, :quit)
    elseif ctrl && k == KEY_Z
        shift ? redo_edit!(st) : undo_edit!(st)
    elseif ctrl && k == KEY_Y
        redo_edit!(st)
    elseif ctrl && k == KEY_N
        open_picker!(st, false)
    elseif k == KEY_DELETE || k == KEY_BACKSPACE
        delete_selection!(st)
    elseif k == Int32('+') || k == Int32('=')
        zoom_by!(st, r, ZOOM_STEP)
    elseif k == Int32('-')
        zoom_by!(st, r, 1.0f0 / ZOOM_STEP)
    elseif k == Int32('0')
        fit!(st, r)
    elseif k == KEY_ESCAPE
        if st.dragging || st.pressing
            cancel_pointer!(st)
        else
            select_node!(st, 0)
        end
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
    # the window being closed with unsaved changes: ask first
    if ui.input.close_requested && st.confirm_action === :none
        ui.input.close_requested = false
        request!(st, :quit)
    end
    st.quit && (ui.input.quit = true)
    keys!(ui, st)
    # The graph is drawn first, in the rectangle of the last frame, under the widgets (its own is
    # transparent): so that the popover of the picker, a widget, is above it, as a canvas drawn after
    # the base layer would be above every widget.
    graph_view!(list, ui, st, GRAPH_ID)
    timeline_view!(list, ui, st, TIMELINE_ID)
    style_view!(list, ui, st, STYLE_ID)
    begin_vstack!(ui; gap = 0.0f0, weight = 1.0f0)
    menu_view!(ui, st)
    toolbar_view!(ui, st)
    begin_hstack!(ui; gap = 0.0f0, weight = 1.0f0)
    begin_vstack!(ui; gap = 0.0f0, weight = 1.0f0)
    ui_canvas!(ui, GRAPH_ID; weight = 1.0f0)
    st.tab = ui_tab_bar!(ui, widget_id("dock_tabs"), st.tab, ["Vessels", "History", "Timeline"]; height = 32.0f0)
    if st.tab == Int32(2)
        history_view!(ui, st.model.history)
    elseif st.tab == Int32(3)
        ui_canvas!(ui, TIMELINE_ID; height = 290.0f0)
    else
        table_view!(ui, st)
    end
    style_panel!(ui, st)        # always shown, under the tabs of the dock
    end_container!(ui)
    begin_panel!(ui, "Inspector"; width = 330.0f0)
    begin_scroll!(ui, widget_id("inspector_scroll"); weight = 1.0f0)
    inspector_view!(ui, st)
    end_scroll!(ui)
    end_container!(ui)
    end_container!(ui)
    status_view!(ui, st.model.status, st.message)
    end_container!(ui)
    picker_view!(ui, st)
    style_chooser_view!(ui, st)
    files_view!(ui, st)
    solve_view!(ui, st)
    preferences_view!(ui, st)
    help_view!(ui, st)
    end_base!(ui, list)
    end_overlays!(ui, list)
    return nothing
end
