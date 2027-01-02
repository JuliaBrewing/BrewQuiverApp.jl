# The views: the frame, a function of the state, drawn with Strata into a `DrawList`.

const GRAPH_ID = widget_id("graph")
const BREW_NAME_ID = widget_id("brew_name")
const BREW_AUTHOR_ID = widget_id("brew_author")
const BREW_DATE_ID = widget_id("brew_date")

"""
The status bar. A narrow window has room for a few short items only, so it keeps the state of the brew, the
counts as numbers, and whether the file is saved; the rest would be cut off at the right edge.
"""
function status_view!(ui::UIContext, s::StatusInfo, message::String, narrow::Bool)::Nothing
    begin_status_bar!(ui)
    isempty(message) || ui_status_item!(ui, string("✖ ", message))
    if narrow
        ui_status_item!(ui, s.brewed ? "Brewed" : "Does not brew")
        ui_status_item!(ui, string("⚠ ", s.warning_count))
        ui_status_item!(ui, string("✱ ", s.changed_count))
        ui_status_item!(ui, s.dirty ? "unsaved" : "saved")
        end_status_bar!(ui)
        return nothing
    end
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

"Windows narrower than this (logical pixels) show one panel at a time."
const NARROW_WIDTH = 900.0f0

"The label of a toolbar button: none in a narrow window, where the icons say it."
tb_label(narrow::Bool, text::String)::String = narrow ? "" : text

"""
The toolbar. Save is File → Save and Undo and Redo are Edit → Undo and Edit → Redo, so the toolbar does not
repeat them: it keeps what acts on the quiver and on the camera, where a button saves a trip to a menu.
"""
function toolbar_view!(ui::UIContext, st::AppState)::Nothing
    r = graph_rect(ui)
    narrow = st.narrow
    stat = st.model.status
    open_quiver = st.session !== nothing
    begin_hstack!(ui; gap = 4.0f0, padding = Edges(6.0f0, 8.0f0, 6.0f0, 8.0f0), height = TOOLBAR_HEIGHT)
    ui_icon_button!(ui, widget_id("tb_add"), ICON_PLUS, tb_label(narrow, "Add lot"); disabled = !open_quiver) && open_picker!(st, false)
    ui_icon_button!(ui, widget_id("tb_delete"), ICON_TRASH, tb_label(narrow, "Delete");
                    disabled = !open_quiver || st.model.detail.kind == DETAIL_NONE) && delete_selection!(st)
    ui_icon_button!(ui, widget_id("tb_stage"), ICON_ROUTE, tb_label(narrow, "Add stage"); disabled = !open_quiver) && add_stage!(st)
    ui_icon_button!(ui, widget_id("tb_arrange"), ICON_GRID, tb_label(narrow, "Arrange"); disabled = !open_quiver) && arrange!(st)
    ui_separator!(ui; vertical = true)
    ui_icon_button!(ui, widget_id("tb_zoom_in"), ICON_ZOOM_IN, tb_label(narrow, "Zoom in")) && zoom_by!(st, r, ZOOM_STEP)
    ui_icon_button!(ui, widget_id("tb_zoom_out"), ICON_ZOOM_OUT, tb_label(narrow, "Zoom out")) && zoom_by!(st, r, 1.0f0 / ZOOM_STEP)
    ui_icon_button!(ui, widget_id("tb_fit"), ICON_EXPAND, tb_label(narrow, "Fit")) && fit!(st, r)
    # a quiver with no file: new from a template, or the web, where there is no file system to name
    name = isempty(stat.file) ? (open_quiver ? "unsaved quiver" : "no quiver open") : stat.file
    narrow || ui_label!(ui, string("  ", name, stat.dirty ? " •" : ""); weight = 1.0f0)
    end_container!(ui)
    return nothing
end

const THEME_ID = widget_id("theme_button")

"The button that goes from one theme to the other: it shows the one it goes to, the sun or the moon."
function theme_button!(ui::UIContext, st::AppState)::Nothing
    light = st.light
    ui_icon_button!(ui, THEME_ID, light ? ICON_MOON : ICON_SUN; variant = VARIANT_GHOST,
                    size = light ? 23.0f0 : 17.0f0,          # the moon is drawn smaller than the sun
                    min_w = 30.0f0, height = 26.0f0) && set_light!(st, !light)
    ui_tooltip!(ui, THEME_ID, light ? "Dark theme" : "Light theme")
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
        ui_menu_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_save"), "Save"; shortcut = "Ctrl+S", disabled = !open_quiver) && save_file!(st)
        ui_menu_item!(ui, widget_id("mi_save_as"), "Save as…"; shortcut = "Ctrl+Shift+S",
                      disabled = !open_quiver) && save_as_dialog!(st)
        ui_menu_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_import"), "Import a BeerJSON recipe…") && request!(st, :import)
        ui_menu_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_quit"), "Quit"; shortcut = "Ctrl+Q") && request!(st, :quit)
        end_menu!(ui)
    end
    if begin_menu!(ui, widget_id("menu_edit"), "Edit")
        ui_menu_item!(ui, widget_id("mi_undo"), isempty(stat.undo) ? "Undo" : string("Undo ", stat.undo);
                      shortcut = "Ctrl+Z", disabled = isempty(stat.undo)) && undo_edit!(st)
        ui_menu_item!(ui, widget_id("mi_redo"), isempty(stat.redo) ? "Redo" : string("Redo ", stat.redo);
                      shortcut = "Ctrl+Y", disabled = isempty(stat.redo)) && redo_edit!(st)
        ui_menu_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_add"), "Add a lot…"; shortcut = "Ctrl+N") && open_picker!(st, false)
        ui_menu_item!(ui, widget_id("mi_water"), "Add water") && add_water!(st)
        ui_menu_item!(ui, widget_id("mi_stage"), "Add a stage") && add_stage!(st)
        ui_menu_item!(ui, widget_id("mi_delete"), "Delete"; shortcut = "Del",
                      disabled = st.model.detail.kind == DETAIL_NONE) && delete_selection!(st)
        ui_menu_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_arrange"), "Arrange the nodes") && arrange!(st)
        ui_menu_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_solve"), "Solve for a target…"; disabled = !open_quiver) && open_solve!(st)
        end_menu!(ui)
    end
    if begin_menu!(ui, widget_id("menu_view"), "View")
        ui_menu_item!(ui, widget_id("mi_prefs"), "Preferences…"; shortcut = "Ctrl+,") && (st.prefs_open = true)
        ui_menu_item!(ui, widget_id("mi_theme"), st.light ? "Dark theme" : "Light theme") && set_light!(st, !st.light)
        ui_menu_separator!(ui)
        ui_menu_item!(ui, widget_id("mi_zoom_in"), "Zoom in"; shortcut = "+") && zoom_by!(st, r, ZOOM_STEP)
        ui_menu_item!(ui, widget_id("mi_zoom_out"), "Zoom out"; shortcut = "-") && zoom_by!(st, r, 1.0f0 / ZOOM_STEP)
        ui_menu_item!(ui, widget_id("mi_fit"), "Fit to window"; shortcut = "0") && fit!(st, r)
        end_menu!(ui)
    end
    if begin_menu!(ui, widget_id("menu_help"), "Help")
        ui_menu_item!(ui, widget_id("mi_shortcuts"), "Keyboard shortcuts"; shortcut = "F1") && (st.help_open = true)
        end_menu!(ui)
    end
    ui_spacer!(ui; weight = 1.0f0)
    # the name and the version, as they were before the logo: the logo draws the mark, not the number
    if !st.narrow
        ui_label!(ui, "BrewQuiver"; bold = true)
        ui_label!(ui, string("v", APP_VERSION); color = with_alpha(ui.theme.text, 0x99))
    end
    theme_button!(ui, st)
    ui_canvas!(ui, GITHUB_ID; width = GITHUB_SIZE + 4.0f0, height = GITHUB_SIZE + 4.0f0, weight = 0.0f0)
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

"One field of the brew's line: its name, then a field beside it to type in."
function slot!(ui::UIContext, id::WidgetID, name::String, buf::TextBuffer, width::Float32,
               placeholder::String)::Nothing
    begin_hstack!(ui; gap = 6.0f0, width = width)
    ui_label!(ui, name; size_px = 12.0f0, bold = true, color = ui.theme.text_muted)
    ui_text_input!(ui, id, buf; placeholder = placeholder, weight = 1.0f0, height = 22.0f0)
    end_container!(ui)
    return nothing
end

"""
The brew, its author and its date, each a field to type in. What is typed stays in the window: a
`.quiver.json` has nowhere to keep these three (BrewQuiver stores free data per node, nothing on the quiver
itself), so they are not saved with the brew and a quiver that is opened or started comes with them empty.
"""
function brew_line!(ui::UIContext, st::AppState)::Nothing
    narrow = st.narrow
    begin_hstack!(ui; gap = narrow ? 16.0f0 : 28.0f0,
                  padding = Edges(5.0f0, narrow ? 12.0f0 : 14.0f0, 3.0f0, narrow ? 12.0f0 : 14.0f0),
                  height = BREW_HEIGHT)
    slot!(ui, BREW_NAME_ID, "Brew:", st.brew_name, narrow ? 260.0f0 : 340.0f0, "name it")
    if !narrow
        slot!(ui, BREW_AUTHOR_ID, "Author(s):", st.brew_author, 300.0f0, "who brews it")
        slot!(ui, BREW_DATE_ID, "Date:", st.brew_date, 190.0f0, "when")
    end
    ui_spacer!(ui; weight = 1.0f0)
    end_container!(ui)
    return nothing
end

"""
The head: two columns. At the left three rows — the brew's line, the toolbar and the tabs of the dock — and at
the right a narrow column beside all three, with the logo and the version of the package. A narrow window has
no room for the logo beside the toolbar, so there it takes the brew's row alone and the rest the whole width.
"""
function head!(ui::UIContext, st::AppState)::Nothing
    if st.narrow
        # the brew's row is one line high, too little for the logo: it stands beside the toolbar instead
        brew_line!(ui, st)
        begin_hstack!(ui; gap = 0.0f0, height = TOOLBAR_HEIGHT)
        toolbar_view!(ui, st)
        ui_canvas!(ui, LOGO_ID; width = 104.0f0, height = TOOLBAR_HEIGHT, weight = 0.0f0)
        end_container!(ui)
        tabs!(ui, st)
        return nothing
    end
    begin_hstack!(ui; gap = 0.0f0, height = HEAD_HEIGHT)
    begin_vstack!(ui; gap = 0.0f0, weight = 1.0f0)
    brew_line!(ui, st)
    toolbar_view!(ui, st)
    tabs!(ui, st)
    end_container!(ui)
    ui_canvas!(ui, LOGO_ID; width = LOGO_WIDE_WIDTH, height = HEAD_HEIGHT, weight = 0.0f0)
    end_container!(ui)
    return nothing
end

"The rows of the head: the brew's line, the toolbar and the tabs, which the logo stands beside."
const BREW_HEIGHT = 28.0f0
const TOOLBAR_HEIGHT = 46.0f0
const TABS_HEIGHT = 32.0f0
const HEAD_HEIGHT = BREW_HEIGHT + TOOLBAR_HEIGHT + TABS_HEIGHT
const LOGO_WIDE_WIDTH = 190.0f0

"Where the split between a tab's panel and the quiver opens, the first time that tab is shown."
const SPLIT_RATIOS = (0.46f0, 0.46f0, 0.46f0, 0.66f0)

"The least the panel of a tab may be dragged to: the header and about two rows."
const MIN_PANEL = 110.0f0

"The tabs of the dock, and the one the user is on."
function tabs!(ui::UIContext, st::AppState)::Int32
    st.narrow && return (st.ntab = ui_tab_bar!(ui, widget_id("narrow_tabs"), st.ntab,
                                               ["Lots", "Vessels", "History", "Time", "Inspect"];
                                               height = TABS_HEIGHT))
    return (st.tab = ui_tab_bar!(ui, widget_id("dock_tabs"), st.tab,
                                 ["Lots", "Vessels", "History", "Timeline"]; height = TABS_HEIGHT))
end

"The panel of the tab the user is on: a table, the history or the timeline."
function tab_panel!(ui::UIContext, st::AppState, tab::Int32)::Nothing
    if tab == Int32(1)
        lots_view!(ui, st; height = 0.0f0, weight = 1.0f0)
    elseif tab == Int32(2)
        table_view!(ui, st; height = 0.0f0, weight = 1.0f0)
    elseif tab == Int32(3)
        history_view!(ui, st.model.history)
    else
        timeline_bar!(ui, st)
        ui_canvas!(ui, TIMELINE_ID; weight = 1.0f0)
    end
    return nothing
end

"""
The body: the panel of the tab above with the glass and the dials beside it, the quiver below, and a split
between them that the user can drag. A narrow window has no room for a second column, so there the glass and
the dials are a tab of their own, which takes the whole body.
"""
function body!(ui::UIContext, st::AppState)::Nothing
    narrow = st.narrow
    # on a phone the Inspect tab takes the whole body: the glass, the dials and the detail do not fit over
    # the quiver as well, and the quiver is a tap away on any of the other tabs
    if narrow && st.ntab == Int32(5)
        narrow_inspector!(ui, st)
        return nothing
    end
    # each tab keeps the split where the user left it, and opens where it suits: a table wants less room
    # than the timeline, which is drawn row by row and has nowhere to put what does not fit
    at = narrow ? st.ntab : st.tab
    begin_split!(ui, widget_id(string("body_split_", at)); vertical = true,
                 default_ratio = SPLIT_RATIOS[clamp(Int(at), 1, 4)], min_px = MIN_PANEL, weight = 1.0f0)
    if narrow
        tab_panel!(ui, st, st.ntab)
    else
        begin_hstack!(ui; gap = 0.0f0, weight = 1.0f0)
        begin_vstack!(ui; gap = 0.0f0, weight = 1.0f0)
        tab_panel!(ui, st, st.tab)
        end_container!(ui)
        dial_panel!(ui, st)
        end_container!(ui)
    end
    split_second!(ui)
    ui_label!(ui, "QUIVER"; size_px = 11.0f0, color = ui.theme.text_muted, bold = true)
    ui_canvas!(ui, GRAPH_ID; weight = 1.0f0)
    end_split!(ui)
    return nothing
end

"""
    render!(list, state, ui, width, height, metrics)

Draws one frame of the application: the menu bar, the head (the brew over the toolbar, and the logo), the tabs
with their panel, the quiver under them, the inspector at the foot, and the status bar. What the user selects
in the graph or in a table is selected in the session and shows everywhere.
"""
function render!(list::DrawList, st::AppState, ui::UIContext, w::Float32, h::Float32,
                 metrics::AppMetrics)
    reset!(list)
    # at every frame: it is what the user chose, at the zoom of the window (Ctrl+plus), which Strata would
    # otherwise apply to the theme it started with
    set_theme!(ui, scale_theme(app_theme(st), ui.ui_scale))
    set_density!(ui, DENSITY_COMPACT)
    begin_frame!(ui, Rect(0.0f0, 0.0f0, w, h), 0.016f0)
    # the window being closed with unsaved changes: ask first
    if ui.input.close_requested && st.confirm_action === :none
        ui.input.close_requested = false
        request!(st, :quit)
    end
    keys!(ui, st)
    narrow = w < NARROW_WIDTH
    changed = narrow != st.narrow
    st.narrow = narrow
    changed && rebuild_table!(st)                  # a narrow Lots tab drops its last three columns
    # The graph is drawn first, in the rectangle of the last frame, under the widgets (its own is
    # transparent): so that the popover of the picker, a widget, is above it, as a canvas drawn after
    # the base layer would be above every widget. A canvas the frame does not lay out keeps the
    # rectangle it had, so each is drawn only while its place is on the screen.
    inspecting = st.narrow && st.ntab == Int32(5)     # the Inspect tab of a phone takes the whole body
    inspecting || graph_view!(list, ui, st, GRAPH_ID)
    timeline_view!(list, ui, st, TIMELINE_ID)
    (!st.narrow || inspecting) && style_view!(list, ui, st, STYLE_ID)
    # only the foot of a wide window draws the still life, and only for a lot that has one
    (!st.narrow && st.model.detail.art != ART_NONE) && art_view!(list, ui, st, ART_ID)
    logo_view!(list, ui, st, LOGO_ID)
    begin_vstack!(ui; gap = 0.0f0, weight = 1.0f0)
    menu_view!(ui, st)
    head!(ui, st)
    body!(ui, st)
    st.narrow || inspector_panel!(ui, st)
    status_view!(ui, st.model.status, st.message, st.narrow)
    end_container!(ui)
    node_picker_view!(ui, st)
    lot_amount_view!(ui, st)
    lot_goes_view!(ui, st)
    picker_view!(ui, st)
    style_chooser_view!(ui, st)
    files_view!(ui, st)
    solve_view!(ui, st)
    preferences_view!(ui, st)
    help_view!(ui, st)
    ui.theme.bg == app_theme(st).bg || Strata.ui_request_frame!(ui)      # the theme just changed: draw it now
    end_base!(ui, list)
    github_view!(list, ui, st, GITHUB_ID)       # on the menu bar: drawn after the widgets, which cover it
    end_overlays!(ui, list)
    # Last, once the menu, the keys and the dialog about unsaved changes have all had their say: the shell
    # reads this after the frame and leaves its loop. Asked at the head of the frame instead, it would miss
    # the click that set it and wait for an event that never comes, which is the window refusing to close.
    st.quit && (ui.input.quit = true)
    return nothing
end
