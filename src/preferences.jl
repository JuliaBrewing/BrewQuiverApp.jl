# The preferences window: the units quantities are shown and typed in (kept in UICore's configuration
# file, shared with the other frontends), and the models the quiver is brewed with (a step of the
# history, saved with nothing: they belong to the session).

"Brews the session with the choice `index` of the models of `kind` (a step of the history)."
function choose_model!(st::AppState, kind::Symbol, index::Int)::Bool
    s = st.session
    s === nothing && return false
    model_index(s, kind) == index && return true
    return attempt!(st) do
        apply!(s, set_model(s, kind, index))
    end
end

"Shows and reads the role in the choice `index` of its units from now on (and saves the choice)."
function choose_unit!(st::AppState, role::Symbol, index::Int)::Nothing
    set_prefs!(st, with_unit(st.prefs, role, index))
    return nothing
end

const PREFS_ID = widget_id("preferences")

function preferences_view!(ui::UIContext, st::AppState)::Nothing
    st.prefs_open || return nothing
    if begin_modal!(ui, PREFS_ID, "Preferences"; width = 540.0f0, height = 640.0f0)
        st.prefs_open = false
        end_modal!(ui)
        return nothing
    end
    begin_scroll!(ui, widget_id("prefs_scroll"); weight = 1.0f0)
    ui_label!(ui, "Appearance"; bold = true)
    begin_hstack!(ui; gap = 8.0f0, height = 34.0f0)
    ui_label!(ui, "Theme"; weight = 1.0f0)
    cur = st.light ? Int32(2) : Int32(1)
    i = ui_dropdown!(ui, widget_id("pf_theme"), cur, ["Dark", "Light"]; width = 140.0f0, height = 30.0f0)
    end_container!(ui)
    i != cur && set_light!(st, i == Int32(2))
    ui_separator!(ui)
    ui_label!(ui, "Units"; bold = true)
    ui_label!(ui, "Shown and typed in these, for every frontend of BrewQuiver.";
              color = ui.theme.text_muted)
    for c in unit_choices(st.prefs)
        cur = Int32(c.chosen)
        begin_hstack!(ui; gap = 8.0f0, height = 34.0f0)
        ui_label!(ui, uppercasefirst(c.label); weight = 1.0f0)
        i = ui_dropdown!(ui, widget_id(string("pf_unit_", c.role)), cur, c.choices;
                         width = 140.0f0, height = 30.0f0)
        end_container!(ui)
        i != cur && choose_unit!(st, c.role, Int(i))
    end
    ui_separator!(ui)
    ui_label!(ui, "Models"; bold = true)
    s = st.session
    if s === nothing
        ui_label!(ui, "Open a quiver to choose the models it is brewed with.";
                  color = ui.theme.text_muted)
    else
        ui_label!(ui, "Each change brews the quiver again, and can be undone.";
                  color = ui.theme.text_muted)
        for c in model_choices(s)
            cur = Int32(c.chosen)
            begin_hstack!(ui; gap = 8.0f0, height = 34.0f0)
            ui_label!(ui, uppercasefirst(c.label); weight = 1.0f0)
            i = ui_dropdown!(ui, widget_id(string("pf_model_", c.kind)), cur, c.choices;
                             width = 180.0f0, height = 30.0f0)
            end_container!(ui)
            i != cur && choose_model!(st, c.kind, Int(i))
        end
    end
    end_scroll!(ui)
    begin_hstack!(ui; gap = 8.0f0, height = 34.0f0)
    ui_spacer!(ui; weight = 1.0f0)
    ui_button!(ui, widget_id("pf_close"), "Close"; min_w = 90.0f0, height = 32.0f0) && (st.prefs_open = false)
    end_container!(ui)
    end_modal!(ui)
    return nothing
end

"The index among the choices of the models of `kind` that the session brews with."
function model_index(s::Session, kind::Symbol)::Int
    for c in model_choices(s)
        c.kind === kind && return c.chosen
    end
    return 1
end
