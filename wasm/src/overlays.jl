# What is only for the desktop, or reads a caught exception, replaced in the WebAssembly build (the native methods
# are untouched). The browser has no file system and no operating system dialogs: the file the user asks for is a
# request in `file_request` that the host (host/) answers with a file input or a download, giving or taking the
# text of the file (`bq_open`, `bq_save`). The `catch` has no variable: this build cannot read a caught exception
# (UICore's extension says "not valid" the same way).

const NO_TEXT = "not valid (the WebAssembly build has no text for it)"

WasmTarget.@wasm_overlay function BrewQuiverApp.attempt!(f, st::BrewQuiverApp.AppState)::Bool
    ok = true
    st.message = ""
    try
        f()
    catch
        st.message = NO_TEXT
        ok = false
    end
    BrewQuiverApp.refresh!(st)
    return ok
end

WasmTarget.@wasm_overlay function BrewQuiverApp.guarded!(f, st::BrewQuiverApp.AppState)::Bool
    try
        f()
        return true
    catch
        st.message = NO_TEXT
        return false
    end
end

WasmTarget.@wasm_overlay BrewQuiverApp.open_dialog!(st::BrewQuiverApp.AppState)::Nothing = (st.file_request = :open; nothing)
WasmTarget.@wasm_overlay BrewQuiverApp.import_dialog!(st::BrewQuiverApp.AppState)::Nothing = (st.file_request = :import; nothing)
WasmTarget.@wasm_overlay BrewQuiverApp.save_as_dialog!(st::BrewQuiverApp.AppState)::Nothing =
    (st.session === nothing || (st.file_request = :save); nothing)
WasmTarget.@wasm_overlay BrewQuiverApp.save_file!(st::BrewQuiverApp.AppState)::Bool =
    (st.session === nothing || (st.file_request = :save); false)
WasmTarget.@wasm_overlay BrewQuiverApp.save_to!(st::BrewQuiverApp.AppState, path::String)::Bool =
    (st.session === nothing || (st.file_request = :save); false)
WasmTarget.@wasm_overlay BrewQuiverApp.finish_dialog!(st::BrewQuiverApp.AppState)::Nothing = nothing
WasmTarget.@wasm_overlay BrewQuiverApp.import_recipe!(st::BrewQuiverApp.AppState, path::String, which::Int)::Bool = false

# the units are not saved in a file (the host keeps them in the browser's storage)
WasmTarget.@wasm_overlay function BrewQuiverApp.set_prefs!(st::BrewQuiverApp.AppState, prefs::BrewQuiverUICore.UnitPreferences)::Nothing
    st.prefs = prefs
    st.session === nothing || (BrewQuiverUICore.set_units!(st.session, prefs); BrewQuiverApp.refresh!(st))
    return nothing
end

# ---- what UICore does not yet give in the WebAssembly build ------------------------------------------------
# (see the issues of BrewQuiverUICore.jl): templates, the catalog of ingredients, the units and models windows and the
# solver. Each says so in the status bar instead of compiling a path with abstract types; they are lifted as UICore
# gets concrete ones.

const NOT_YET = "not in the web version yet"

for f in (:add_lot!, :change_ingredient!, :new_from_template!)
    @eval WasmTarget.@wasm_overlay function BrewQuiverApp.$f(st::BrewQuiverApp.AppState, name::String)::Bool
        st.message = NOT_YET
        return false
    end
end
for f in (:add_water!, :add_stage!, :run_solve!)
    @eval WasmTarget.@wasm_overlay function BrewQuiverApp.$f(st::BrewQuiverApp.AppState)::Bool
        st.message = NOT_YET
        return false
    end
end
for f in (:preferences_view!, :solve_view!, :picker_view!)
    @eval WasmTarget.@wasm_overlay function BrewQuiverApp.$f(ui::Strata.UIContext, st::BrewQuiverApp.AppState)::Nothing
        if st.prefs_open || st.solve_open || st.picker_open
            st.prefs_open = false; st.solve_open = false; st.picker_open = false
            st.message = NOT_YET
        end
        return nothing
    end
end
WasmTarget.@wasm_overlay function BrewQuiverApp.open_picker!(st::BrewQuiverApp.AppState, change::Bool)::Nothing
    st.message = NOT_YET
    return nothing
end

# ---- until UICore fixes them (issue 35) ------------------------------------------------------------------
# `select!` removes the duplicates with `unique!`, which builds a Set of a union type at run time
function _add_unique!(out::Vector{BrewQuiverUICore.ItemRef}, r::BrewQuiverUICore.ItemRef)::Nothing
    for x in out
        x == r && return nothing
    end
    push!(out, r)
    return nothing
end

WasmTarget.@wasm_overlay function BrewQuiverUICore.select!(s::BrewQuiverUICore.Session, refs::BrewQuiverUICore.ItemRef...)
    BrewQuiverUICore._check_refs(s, refs)
    out = BrewQuiverUICore.ItemRef[]
    for r in refs
        _add_unique!(out, r)
    end
    s.selection = out
    return s
end

# the style is kept with SetView, whose key check dispatches on a Val of a run-time symbol
WasmTarget.@wasm_overlay function BrewQuiverApp.choose_style!(st::BrewQuiverApp.AppState, id::String)::Bool
    st.message = NOT_YET
    return false
end

# the file dialog of the window scans the file system; the web build asks the host for files instead
WasmTarget.@wasm_overlay BrewQuiverApp.dialog_view!(ui::Strata.UIContext, st::BrewQuiverApp.AppState)::Nothing = nothing
WasmTarget.@wasm_overlay BrewQuiverApp.import_view!(ui::Strata.UIContext, st::BrewQuiverApp.AppState)::Nothing = nothing
