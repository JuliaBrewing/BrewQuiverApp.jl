# Writes the pictures of docs/images that come from the application itself, so that they can be made again
# when the window changes:
#
#     julia --project tools/screenshots.jl            # all of them
#     julia --project tools/screenshots.jl timeline   # only the ones whose name holds "timeline"
#
# They are rendered on the CPU (no display, no GPU), the way the tests are. The pictures of the web version
# (web-*.png) are taken in a browser and are not written here.

using BrewQuiverApp
using Strata
const A = BrewQuiverApp

const DATA = joinpath(@__DIR__, "..", "test", "data")
const OUT = joinpath(@__DIR__, "..", "docs", "images")
const SINGLE = joinpath(DATA, "single_batch.quiver.json")
const PARTI = joinpath(DATA, "fullers_partigyle.quiver.json")

"The state of a quiver, with `setup!` run on it before the frames are drawn."
function shot(name::String, path::String; width::Int = 1440, height::Int = 900, frames::Int = 4,
              setup! = identity)
    isempty(ARGS) || any(a -> occursin(a, name), ARGS) || return nothing
    st = isempty(path) ? A.AppState(; prefs_path = "none.toml") : A.AppState(path)
    setup!(st)
    fb = A.snapshot(st; width = width, height = height)
    for _ in 2:frames
        fb = A.snapshot(st; width = width, height = height)
    end
    file = joinpath(OUT, string(name, ".png"))
    export_png(file, fb)
    println("wrote ", file)
    return nothing
end

"Selects the node of `label`."
function pick!(st::A.AppState, label::Symbol)
    i = findfirst(n -> n.label === label, st.model.nodes)
    i === nothing || A.select_node!(st, i)
    return nothing
end

shot("main-window-single-batch", SINGLE; setup! = st -> begin
    pick!(st, :pale); A.commit_field!(st, :amount, "4.8 kg"); pick!(st, :kettle)
end)
shot("main-window-parti-gyle", PARTI; setup! = st -> pick!(st, :fermentor1))
shot("main-window-parti-gyle-fit", PARTI; setup! = st -> (st.centered = false; st.zoom = 0.28f0))
shot("viewer-single-batch", SINGLE; setup! = st -> pick!(st, :kettle))
shot("viewer-parti-gyle", PARTI)
shot("editor-amount", SINGLE; setup! = st -> (pick!(st, :pale); A.commit_field!(st, :amount, "4.8 kg")))
shot("editor-picker", SINGLE; setup! = st -> (pick!(st, :pale); A.open_picker!(st, true)))
shot("timeline", PARTI; setup! = st -> (st.tab = Int32(4)))
shot("solve", SINGLE; setup! = st -> (pick!(st, :bottles); A.open_solve!(st)))
shot("preferences", SINGLE; setup! = st -> (st.prefs_open = true))
shot("file-dialog", SINGLE; setup! = st -> (st.native = false; A.request!(st, :open)))
# the layout of 0.0.2, for docs/design.md
shot("layout-wide", SINGLE)
shot("layout-selected", SINGLE; setup! = st -> pick!(st, :kettle))
shot("layout-dry", SINGLE; setup! = st -> pick!(st, :pale))
shot("layout-nodes", SINGLE; setup! = st -> (pick!(st, :kettle); st.node_pick_open = true))
shot("layout-parti-gyle", PARTI)
shot("phone-lots", SINGLE; width = 412, height = 915)
shot("phone-inspect", SINGLE; width = 412, height = 915, setup! = st -> (st.ntab = Int32(5)))

"""
The still life of every form UICore's `lot_form` gives a lot, side by side, for the table of docs/design.md.
Not a window: the drawings alone, each in a box the size the inspector gives it, on the dark theme's surface.
"""
function forms_strip()
    isempty(ARGS) || any(a -> occursin(a, "ingredient-forms"), ARGS) || return nothing
    forms = (:grain, :sugar, :extract, :fruit, :cone, :pellet, :extract_hop, :dry, :slurry, :salt, :acid,
             :water)
    w = 124; h = 164
    fb = Framebuffer(w * length(forms), h)
    clear!(fb, A.APP_DARK.surface)
    list = DrawList(65536); Strata.reset!(list)
    for (i, f) in enumerate(forms)
        A.ingredient_art!(list, A.art_kind(f), A.art_tint(f, rgba(0, 0, 0), false),
                          Rect(Float32((i - 1) * w + 8), 8.0f0, Float32(w - 16), Float32(h - 16)))
    end
    Strata.execute!(fb, list, Strata.empty_sdf_atlas())
    file = joinpath(OUT, "ingredient-forms.png")
    export_png(file, fb)
    println("wrote ", file)
    return nothing
end
forms_strip()
