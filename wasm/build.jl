# Bakes the glyph atlas, writes the ES300 shaders and compiles BrewQuiverAppWeb to WebAssembly (WasmGC):
#   julia --project=wasm wasm/build.jl
# BQ_OPT is O2 (the default) or O3, Os, Oz. Derived from the build script of the web example of Strata.jl (Apache-2.0).

using Strata
using WasmTarget
include(joinpath(@__DIR__, "src", "BrewQuiverAppWeb.jl"))
using .BrewQuiverAppWeb

const OUT = get(ENV, "BQ_WEB_OUT", joinpath(@__DIR__, "build", "web"))

function _opt_level()::Symbol
    name = get(ENV, "BQ_OPT", "O2")
    name in ("O2", "O3", "Os", "Oz") || error("BQ_OPT must be O2, O3, Os, or Oz")
    return Symbol(name)
end

mkpath(OUT)

function write_web_shaders(dir::String)::Nothing
    mkpath(dir)
    for (kind, name) in ((GPU_SHADER_MAIN_VERT, "main.vert.glsl"), (GPU_SHADER_MAIN_FRAG, "main.frag.glsl"),
                         (GPU_SHADER_KAWASE_VERT, "kawase.vert.glsl"), (GPU_SHADER_KAWASE_FRAG, "kawase.frag.glsl"))
        src = gpu_shader_source(kind, GPU_SHADER_ES300)
        startswith(src, "#version 300 es") || error("web shader " * name)
        write(joinpath(dir, name), src)
    end
    return nothing
end

write_web_shaders(joinpath(OUT, "gl"))
const BIN = joinpath(OUT, "bq_atlas.bin")
println("bq_atlas_bin bytes=", BrewQuiverAppWeb.write_glass_atlas_bin(BIN))

const B = BrewQuiverAppWeb
const E = B.BQState
const X = WasmTarget.WasmExternRef
entries = [
    WasmTarget.Entry(B.bq_new, (Int32, Int32, Int32)),
    WasmTarget.Entry(B.bq_frame, (E, Float32)),
    WasmTarget.Entry(B.bq_pointer, (E, Float32, Float32, Int32, Int32)),
    WasmTarget.Entry(B.bq_wheel, (E, Float32)),
    WasmTarget.Entry(B.bq_key, (E, Int32)),
    WasmTarget.Entry(B.bq_text, (E, Int32)),
    WasmTarget.Entry(B.bq_fps, (E, Float32)),
    WasmTarget.Entry(B.bq_mode, (E,)),
    WasmTarget.Entry(B.bq_changed, (E,)),
    WasmTarget.Entry(B.bq_set_cache, (E, Int32)),
    WasmTarget.Entry(B.bq_set_dirty, (E, Int32)),
    WasmTarget.Entry(B.bq_blit, (E,)),
    WasmTarget.Entry(B.bq_present, (E,)),
    WasmTarget.Entry(B.bq_set_draw, (E, Int32)),
    WasmTarget.Entry(B.bq_set_idle, (E, Int32)),
    WasmTarget.Entry(B.bq_draw, (E,)),
    WasmTarget.Entry(B.bq_export, (E,)),
    WasmTarget.Entry(B.bq_atlas_len, (E,)),
    WasmTarget.Entry(B.bq_push_pointer, (E, Float32, Float32, Int32, Int32)),
    WasmTarget.Entry(B.bq_push_wheel, (E, Float32)),
    WasmTarget.Entry(B.bq_push_key, (E, Int32)),
    WasmTarget.Entry(B.bq_push_key_mod, (E, Int32, Int32)),
    WasmTarget.Entry(B.bq_push_text, (E, Int32)),
    WasmTarget.Entry(B.bq_ring_drop, (E,)),
    WasmTarget.Entry(B.web_reserve, (Int32,)),
    WasmTarget.Entry(B.bq_resize, (E, Int32, Int32, Float32)),
    WasmTarget.Entry(B.bq_open, (E, X)),
    WasmTarget.Entry(B.bq_import, (E, X)),
    WasmTarget.Entry(B.bq_file_request, (E,)),
    WasmTarget.Entry(B.bq_save, (E,)),
    WasmTarget.Entry(B.bq_save_base, (E,)),
    WasmTarget.Entry(B.bq_prefs, (E,)),
    WasmTarget.Entry(B.bq_set_prefs, (E, X)),
]

cfg = WasmTarget.Config(optimize = true, opt_level = _opt_level(), exception_mode = :control)
const WASM = joinpath(OUT, "brewquiver.wasm")
t = @elapsed bytes = try
    WasmTarget.compile(entries; config = cfg)
catch err
    mkpath(joinpath(@__DIR__, "build"))
    write(joinpath(@__DIR__, "build", "frame.rejection.txt"), sprint(showerror, err))
    println("rejected: see wasm/build/frame.rejection.txt")
    exit(1)
end
write(WASM, bytes)
println("wasm bytes=", length(bytes), " compile_s=", round(t; digits = 1), " opt=", _opt_level())
