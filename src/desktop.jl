# What is only for the desktop: the native window and the real file system (opening, saving, importing
# BeerJSON, the preferences file). Not on the path of the web build, which has no file system.

# ---- the files ----------------------------------------------------------------------------------------

const QUIVER_EXT = ".quiver.json"

"The text of an error from the file system or the parsers, for the status bar."
file_error_text(e)::String = e isa Union{ArgumentError, ErrorException} ? e.msg : sprint(showerror, e)

"Whether leaving the quiver would lose work: it was edited since it was saved (or has never been saved but was edited)."
function unsaved(st::AppState)::Bool
    s = st.session
    s === nothing && return false
    return isdirty(s) && (filepath(s) !== nothing || canundo(s))
end

"Puts `session` in the window, in the units of the preferences: a new camera, no selection of text."
function adopt!(st::AppState, session::Session)::Nothing
    set_units!(session, st.prefs)
    st.session = session
    st.centered = false
    st.picker_open = false
    st.message = ""
    st.tab = Int32(1)
    st.edit_item = ""
    st.dragging = false; st.pressing = false
    # the brew's line belongs to the quiver that was in the window, and is not saved with it
    st.brew_name = TextBuffer(""); st.brew_author = TextBuffer(""); st.brew_date = TextBuffer("")
    refresh!(st)
    return nothing
end

function remember_dir!(st::AppState, path::String)::Nothing
    d = dirname(abspath(path))
    isdir(d) && (st.last_dir = d)
    return nothing
end

"Runs `f`, putting what it refuses or what fails (a missing file, a bad document) in the status bar."
function guarded!(f, st::AppState)::Bool
    try
        f()
        return true
    catch e
        e isa InterruptException && rethrow()
        st.message = file_error_text(e)
        return false
    end
end

"Starts a new quiver from the template `name` of UICore."
function new_from_template!(st::AppState, name::String)::Bool
    ok = guarded!(st) do
        adopt!(st, Session(template(name)))
    end
    return ok
end

"Opens the `.quiver.json` file at `path`."
function open_path!(st::AppState, path::String)::Bool
    ok = guarded!(st) do
        adopt!(st, open_session(path))
        remember_dir!(st, path)
    end
    return ok
end

"The path with `.quiver.json` at its end, unless it already ends in `.json`."
with_extension(path::String)::String = endswith(path, ".json") ? path : string(path, QUIVER_EXT)

"Saves the quiver at `path` (which becomes its file), or at its own file if `path` is empty. False if it failed."
function save_to!(st::AppState, path::String = "")::Bool
    s = st.session
    s === nothing && return false
    ok = guarded!(st) do
        isempty(path) ? save!(s) : save!(s, with_extension(path))
        remember_dir!(st, filepath(s))
        st.message = ""
    end
    refresh!(st)
    return ok
end

"Save: at the file of the quiver, or, if it has none, asks for one."
function save_file!(st::AppState)::Bool
    s = st.session
    s === nothing && return false
    filepath(s) === nothing && return (save_as_dialog!(st); false)
    return save_to!(st)
end

"""
Whether the operating system has a file dialog to ask: `osascript` on macOS, PowerShell on Windows, and on
Linux `zenity` or `kdialog` (without one of them the dialog of the window is used).
"""
function native_available()::Bool
    Sys.isapple() && return Sys.which("osascript") !== nothing
    Sys.iswindows() && return Sys.which("powershell") !== nothing
    return Sys.which("zenity") !== nothing || Sys.which("kdialog") !== nothing
end

"""
    ask_file!(state, action; title, start_dir, default_name = "")

Asks which file to open (`:open`, `:import`) or save to (`:save`): with the dialog of the operating system if
`state.native` and there is one (it waits for the answer, and cancelling does nothing), else with the one in
the window, which finishes on a later frame.
"""
function ask_file!(st::AppState, action::Symbol; title::String, start_dir::String, default_name::String = "")::Nothing
    if st.native && native_available()
        dir = isdir(start_dir) ? abspath(start_dir) : ""
        path = action === :save ?
            native_save_file(; title, start_dir = dir, filter_ext = "json", default_name) :
            native_open_file(; title, start_dir = dir, filter_ext = "json")
        isempty(path) && return nothing
        st.dialog.result_path = path
        st.dialog_action = action
        finish_dialog!(st)
        return nothing
    end
    open_file_dialog!(st.dialog; mode = action === :save ? FILE_DIALOG_SAVE : FILE_DIALOG_OPEN, title,
                      start_dir, default_name, filter_ext = "json")
    st.dialog_action = action
    return nothing
end

function save_as_dialog!(st::AppState)::Nothing
    st.session === nothing && return nothing
    p = filepath(st.session)
    ask_file!(st, :save; title = "Save the quiver",
              start_dir = p === nothing ? st.last_dir : dirname(abspath(p)),
              default_name = p === nothing ? string("quiver", QUIVER_EXT) : basename(p))
    return nothing
end

open_dialog!(st::AppState)::Nothing = ask_file!(st, :open; title = "Open a quiver", start_dir = st.last_dir)

import_dialog!(st::AppState)::Nothing =
    ask_file!(st, :import; title = "Import a BeerJSON recipe", start_dir = st.last_dir)

"Imports the recipe `which` (an index) of the BeerJSON document at `path`, as a new, unsaved quiver."
function import_recipe!(st::AppState, path::String, which::Int)::Bool
    ok = guarded!(st) do
        adopt!(st, import_recipe(path, which))
        remember_dir!(st, path)
    end
    return ok
end

"The document of a BeerJSON file: its only recipe is imported, with several the user chooses one."
function import_beerjson!(st::AppState, path::String)::Bool
    names = String[]
    ok = guarded!(st) do
        append!(names, recipe_names(path))
        isempty(names) && throw(ArgumentError(string(basename(path), " has no recipes")))
    end
    ok || return false
    if length(names) == 1
        return import_recipe!(st, path, 1)
    end
    st.import_path = path
    st.import_names = names
    return true
end

"Opens `url` in the browser of the system (the web build asks the host: see wasm/src/overlays.jl)."
function open_url!(st::AppState, url::String)::Bool
    st.link = url
    st.open_links || return true
    cmd = Sys.isapple() ? `open $url` : Sys.iswindows() ? `cmd /c start "" $url` : `xdg-open $url`
    try
        run(detach(cmd); wait = false)
    catch
        st.message = "Could not open the browser"
        return false
    end
    return true
end

"""
The document whose text is `text` (the web version has no file): its only recipe is imported, with several the user
chooses one. The status bar says why when it cannot be imported.
"""
function import_beerjson_text!(st::AppState, text::String)::Bool
    names = try_recipe_names_text(text)
    if names isa ImportFailure
        st.message = names.reason
        return false
    end
    if isempty(names)
        st.message = NO_SUCH_RECIPE
        return false
    end
    st.import_text = text
    length(names) == 1 && return import_text_recipe!(st, 1)
    st.import_path = "The file"
    st.import_names = names
    return true
end

"Imports the recipe `which` of the document in `st.import_text`, as a new, unsaved quiver."
function import_text_recipe!(st::AppState, which::Int)::Bool
    s = try_import_recipe_text(st.import_text, which)
    st.import_text = ""
    if s isa ImportFailure
        st.message = s.reason
        return false
    end
    adopt!(st, s)
    return true
end

"Does what waits for the answer (or for there being nothing to lose): `:new`, `:open`, `:import` or `:quit`."
function proceed!(st::AppState, action::Symbol, arg::String)::Nothing
    if action === :new
        new_from_template!(st, arg)
    elseif action === :open
        open_dialog!(st)
    elseif action === :import
        import_dialog!(st)
    elseif action === :quit
        st.quit = true
    end
    return nothing
end

"Asks to do `action`, first asking what to do with the unsaved changes, if there are."
function request!(st::AppState, action::Symbol, arg::String = "")::Nothing
    if unsaved(st)
        st.confirm_action = action
        st.confirm_arg = arg
    else
        proceed!(st, action, arg)
    end
    return nothing
end

"The answer to the question about the unsaved changes: `:save`, `:discard` or `:cancel`."
function answer!(st::AppState, answer::Symbol)::Nothing
    action, arg = st.confirm_action, st.confirm_arg
    st.confirm_action = :none
    answer === :cancel && return nothing
    if answer === :save
        s = st.session
        if s !== nothing && filepath(s) === nothing
            # no file yet: choose one first, and nothing more happens (the user asks again)
            save_as_dialog!(st)
            return nothing
        end
        save_to!(st) || return nothing
    end
    proceed!(st, action, arg)
    return nothing
end

"What the file dialog chose, for what it was opened for."
function finish_dialog!(st::AppState)::Nothing
    path = st.dialog.result_path
    action = st.dialog_action
    st.dialog_action = :none
    isempty(path) && return nothing
    if action === :open
        open_path!(st, path)
    elseif action === :save
        save_to!(st, path)
    elseif action === :import
        import_beerjson!(st, path)
    end
    return nothing
end

# ---- the preferences file ---------------------------------------------------------------------------

prefs_file(st::AppState)::String = isempty(st.prefs_path) ? units_path() : st.prefs_path

"Reads the preferred units from the configuration file; the defaults, and a message, if it cannot be read."
function load_prefs!(st::AppState)::Nothing
    guarded!(st) do
        st.prefs = load_units(prefs_file(st))
        st.session === nothing || (set_units!(st.session, st.prefs); refresh!(st))
    end
    return nothing
end

"Shows and reads the quantities in the units `prefs`, and saves them in the configuration file."
function set_prefs!(st::AppState, prefs::UnitPreferences)::Nothing
    st.prefs = prefs
    st.session === nothing || (set_units!(st.session, prefs); refresh!(st))
    guarded!(st) do
        save_units(prefs, prefs_file(st))
    end
    return nothing
end

# ---- the window ---------------------------------------------------------------------------------------

"""
    BrewQuiverApp.run(path = nothing; backend = Strata.BACKEND_GL, args = String[])

Opens the application, with the quiver in `path` (a `.quiver.json` file), or none. `args` are
those of Strata (`--backend=cpu`, `--headless`, `--frames=20`, ...).
"""
function run(path::Union{Nothing, AbstractString} = nothing; backend::Integer = Strata.BACKEND_GL,
             args::Vector{String} = String[])
    state = AppState(; native = true)
    load_prefs!(state)
    path === nothing || open_path!(state, String(path))
    config = AppConfig(; title = "BrewQuiverApp", width = 1280, height = 800,
                       backend = Int32(backend))
    return run_app!(state, render!; config, args)
end
