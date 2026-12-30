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
WasmTarget.@wasm_overlay BrewQuiverApp.import_recipe!(st::BrewQuiverApp.AppState, path::String, which::Int)::Bool =
    BrewQuiverApp.import_text_recipe!(st, which)

WasmTarget.@wasm_overlay BrewQuiverApp.open_url!(st::BrewQuiverApp.AppState, url::String)::Bool =
    (st.link = url; st.file_request = :link; true)

# the units are not saved in a file (the host keeps them in the browser's storage)
WasmTarget.@wasm_overlay function BrewQuiverApp.set_prefs!(st::BrewQuiverApp.AppState, prefs::BrewQuiverUICore.UnitPreferences)::Nothing
    st.prefs = prefs
    st.session === nothing || (BrewQuiverUICore.set_units!(st.session, prefs); BrewQuiverApp.refresh!(st))
    st.file_request = :prefs       # the host keeps them in the browser's storage
    return nothing
end

# the file dialog of the window scans the file system; the web build asks the host for files instead
WasmTarget.@wasm_overlay BrewQuiverApp.dialog_view!(ui::Strata.UIContext, st::BrewQuiverApp.AppState)::Nothing = nothing
