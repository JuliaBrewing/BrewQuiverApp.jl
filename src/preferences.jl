# The preferences window: the units quantities are shown and typed in (kept in UICore's configuration
# file, shared with the other frontends), and the models the quiver is brewed with (a step of the
# history, saved with nothing: they belong to the session).

const ROLE_LABELS = (fermentable = "Fermentables", hop = "Hops", culture = "Yeast", agent = "Salts and acids",
                     mass = "Other masses", volume = "Volumes", temperature = "Temperature", gravity = "Gravity",
                     color = "Color", absorption = "Absorption", rate = "Rates")
const MODEL_LABELS = (bitterness = "Bitterness", color = "Color", abv = "Alcohol", gravity = "Sugar and gravity")

unit_choice_text(u)::String = u isa Symbol ? "auto" : unit_symbol(u)

function role_options(role::Symbol)::Vector{String}
    return String[unit_choice_text(u) for u in UNIT_CHOICES[role]]
end

function model_options(kind::Symbol)::Vector{String}
    return String[string(nameof(typeof(m))) for m in MODEL_CHOICES[kind]]
end

"The index among the choices of the model of `kind` the session brews with."
function current_model_index(s::Session, kind::Symbol)::Int32
    choices = MODEL_CHOICES[kind]
    cur = get(models(s), kind, first(choices))
    i = findfirst(m -> typeof(m) == typeof(cur), choices)
    return Int32(i === nothing ? 1 : i)
end

"Brews the session with `model` for `kind` (a step of the history)."
function choose_model!(st::AppState, kind::Symbol, index::Int)::Bool
    s = st.session
    s === nothing && return false
    model = MODEL_CHOICES[kind][index]
    typeof(model) == typeof(get(models(s), kind, first(MODEL_CHOICES[kind]))) && return true
    ok = attempt!(st) do
        apply!(s, set_model(s, kind, model))
    end
    return ok
end

"Shows and reads the role in `unit` from now on (and saves the choice)."
function choose_unit!(st::AppState, role::Symbol, index::Int)::Nothing
    unit = UNIT_CHOICES[role][index]
    st.prefs[role] == unit && return nothing
    set_prefs!(st, with_unit(st.prefs, role, unit))
    return nothing
end

const PREFS_ID = widget_id("preferences")

function preferences_view!(ui::UIContext, st::AppState)::Nothing
    st.prefs_open || return nothing
    if begin_modal!(ui, PREFS_ID, "Preferences"; width = 520.0f0, height = 600.0f0)
        st.prefs_open = false
        end_modal!(ui)
        return nothing
    end
    begin_scroll!(ui, widget_id("prefs_scroll"); weight = 1.0f0)
    ui_label!(ui, "Units"; bold = true)
    ui_label!(ui, "Shown and typed in these. Saved for all the frontends of BrewQuiver.";
              color = with_alpha(ui.theme.text, 0x99))
    for role in keys(UNIT_CHOICES)
        opts = role_options(role)
        cur = findfirst(u -> u == st.prefs[role], UNIT_CHOICES[role])
        begin_hstack!(ui; gap = 8.0f0, height = 34.0f0)
        ui_label!(ui, getproperty(ROLE_LABELS, role); weight = 1.0f0)
        i = ui_dropdown!(ui, widget_id(string("pf_unit_", role)), Int32(cur === nothing ? 1 : cur), opts;
                         width = 140.0f0, height = 30.0f0)
        end_container!(ui)
        i != Int32(cur === nothing ? 1 : cur) && choose_unit!(st, role, Int(i))
    end
    ui_separator!(ui)
    ui_label!(ui, "Models"; bold = true)
    s = st.session
    if s === nothing
        ui_label!(ui, "Open a quiver to choose the models it is brewed with.";
                  color = with_alpha(ui.theme.text, 0x99))
    else
        ui_label!(ui, "Each change brews the quiver again, and can be undone.";
                  color = with_alpha(ui.theme.text, 0x99))
        for kind in keys(MODEL_CHOICES)
            cur = current_model_index(s, kind)
            begin_hstack!(ui; gap = 8.0f0, height = 34.0f0)
            ui_label!(ui, getproperty(MODEL_LABELS, kind); weight = 1.0f0)
            i = ui_dropdown!(ui, widget_id(string("pf_model_", kind)), cur, model_options(kind);
                             width = 180.0f0, height = 30.0f0)
            end_container!(ui)
            i != cur && choose_model!(st, kind, Int(i))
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
