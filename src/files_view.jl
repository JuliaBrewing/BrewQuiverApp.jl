# The windows of the files: the question about unsaved changes, the choice of a recipe of a BeerJSON
# document, and Strata's file dialog.

const CONFIRM_ID = widget_id("confirm_unsaved")
const IMPORT_ID = widget_id("import_recipe")
const FILE_DIALOG_ID = widget_id("file_dialog")

confirm_text(action::Symbol)::String =
    action === :quit ? "Quit" : action === :new ? "Start a new quiver" :
    action === :import ? "Import a recipe" : "Open another quiver"

function confirm_view!(ui::UIContext, st::AppState)::Nothing
    st.confirm_action === :none && return nothing
    name = st.session === nothing || filepath(st.session) === nothing ? "The quiver" : basename(filepath(st.session))
    if begin_modal!(ui, CONFIRM_ID, "Unsaved changes"; width = 440.0f0, height = 170.0f0)
        answer!(st, :cancel)                       # Escape, or a click outside
    end
    ui_label!(ui, string(name, " has changes that are not saved."))
    ui_label!(ui, string(confirm_text(st.confirm_action), " without saving them?");
              color = with_alpha(ui.theme.text, 0xb0))
    begin_hstack!(ui; gap = 8.0f0, height = 34.0f0)
    ui_spacer!(ui; weight = 1.0f0)
    ui_button!(ui, widget_id("cf_cancel"), "Cancel"; min_w = 90.0f0, height = 32.0f0,
               variant = VARIANT_SECONDARY) && answer!(st, :cancel)
    ui_button!(ui, widget_id("cf_discard"), "Discard"; min_w = 90.0f0, height = 32.0f0,
               variant = VARIANT_SECONDARY) && answer!(st, :discard)
    ui_button!(ui, widget_id("cf_save"), "Save"; min_w = 90.0f0, height = 32.0f0) && answer!(st, :save)
    end_container!(ui)
    end_modal!(ui)
    return nothing
end

function import_view!(ui::UIContext, st::AppState)::Nothing
    isempty(st.import_names) && return nothing
    if begin_modal!(ui, IMPORT_ID, string(basename(st.import_path), " has several recipes");
                    width = 460.0f0, height = 340.0f0)
        empty!(st.import_names)                    # Escape, or a click outside
        end_modal!(ui)
        return nothing
    end
    ui_label!(ui, "Which one?"; color = with_alpha(ui.theme.text, 0xb0))
    begin_scroll!(ui, widget_id("import_scroll"); weight = 1.0f0)
    chosen = 0
    for (i, n) in enumerate(st.import_names)
        ui_button!(ui, widget_id(string("import_", i)), n; height = 30.0f0,
                   variant = VARIANT_SECONDARY) && (chosen = i)
    end
    end_scroll!(ui)
    end_modal!(ui)
    if chosen != 0
        path = st.import_path
        empty!(st.import_names)
        import_recipe!(st, path, chosen)
    end
    return nothing
end

function dialog_view!(ui::UIContext, st::AppState)::Nothing
    st.dialog.is_open || return nothing
    accepted, scan = ui_file_dialog!(ui, FILE_DIALOG_ID, st.dialog)
    scan && file_dialog_scan_dir!(st.dialog)
    accepted && finish_dialog!(st)
    return nothing
end

function files_view!(ui::UIContext, st::AppState)::Nothing
    confirm_view!(ui, st)
    import_view!(ui, st)
    dialog_view!(ui, st)
    return nothing
end
