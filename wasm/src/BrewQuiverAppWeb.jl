# The web entry of BrewQuiverApp: the same views (render!) compiled to WebAssembly with WasmTarget, with the state,
# the input ring and the exports a JavaScript host calls (host/). Derived from the web example of Strata.jl
# (examples/web/element_viewer, Apache-2.0): the framebuffer, the layer cache, the input ring and the exports are
# its; the application inside is the one of this repository.
module BrewQuiverAppWeb

using Strata
import WasmTarget
import BrewQuiverApp, BrewQuiverUICore
using BrewQuiverUICore: Session
using BrewQuiver: Quiver, readjson

const MODE_FULL   = Int32(0)
const MODE_PREFIX = Int32(1)
const MODE_DIRTY  = Int32(2)
const MODE_STILL  = Int32(3)
const MODE_SCROLL = Int32(4)

const BQ_LIST_CAP = 65536
const RING_CAP    = 256
const KIND_POINTER = Int32(1)
const KIND_WHEEL   = Int32(2)
const KIND_KEY     = Int32(3)
const KIND_TEXT    = Int32(4)
const KIND_ROUTE   = Int32(5)
const KIND_EDIT    = Int32(6)
const _UTF0 = (0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00)

struct WebIn
    kind::Int32
    code::Int32
    mods::Int32
    x::Float32
    y::Float32
    dx::Float32
    dy::Float32
    utf8::NTuple{8,UInt8}
    nutf::Int32
end

mutable struct InRing
    slot::Vector{WebIn}
    n::Int32
    drop::Int32
    last_steps::Int32
end

function InRing()
    return InRing(Vector{WebIn}(undef, RING_CAP), Int32(0), Int32(0), Int32(0))
end

include("shims/fonts.jl")
include("shims/sysinfo.jl")
include("idle.jl")
include("overlays.jl")

mutable struct BQState
    app::BrewQuiverApp.AppState
    ui::UIContext
    list::DrawList
    fb::Framebuffer
    input::InputState
    atlas::SDFFontAtlas
    metrics::AppMetrics
    cache::LayerCache
    cache_on::Bool
    dirty_on::Bool
    last_mode::Int32
    ring::InRing
    present_synced::Bool
    draw::Int32
    gpu::GpuExportBuffer
    pix_sent::Bool
    changed::Bool
    idle::Int32
    gl_latched::Bool
    css_w::Int32
    css_h::Int32
    sx::Float32
    sy::Float32
end

_bg(st::BQState)::ColorRGBA = st.ui.theme.bg

function _mode_delta(before::LayerCacheStats, after::LayerCacheStats)::Int32
    after.unchanged_frames != before.unchanged_frames && return MODE_STILL
    after.scroll_blit_frames != before.scroll_blit_frames && return MODE_SCROLL
    after.dirty_frames != before.dirty_frames && return MODE_DIRTY
    after.prefix_frames != before.prefix_frames && return MODE_PREFIX
    return MODE_FULL
end

function _set_cache!(st::BQState, on::Int32)::Int32
    st.cache_on = on != Int32(0)
    reset!(st.cache)
    st.last_mode = MODE_FULL
    st.present_synced = false
    return Int32(0)
end

function _set_dirty!(st::BQState, on::Int32)::Int32
    next = on != Int32(0)
    if st.dirty_on && !next
        reset!(st.cache)
    end
    st.dirty_on = next
    return Int32(0)
end

function _note!(st::BQState, mode::Int32)::Nothing
    st.last_mode = mode
    st.changed = mode != MODE_STILL
    return nothing
end

function _raster!(st::BQState)::Nothing
    if st.cache_on && st.dirty_on
        before = layer_cache_stats(st.cache)
        execute_cached!(st.fb, st.list, st.atlas, st.cache, st.ui.theme.bg)
        _note!(st, _mode_delta(before, layer_cache_stats(st.cache)))
        return nothing
    end
    clear!(st.fb, st.ui.theme.bg)
    execute!(st.fb, st.list, st.atlas)
    if st.cache.valid
        reset!(st.cache)
    end
    _note!(st, MODE_FULL)
    return nothing
end

function bq_new(w::Int32, h::Int32, atlas_bytes::Int32)::BQState
    (w > Int32(0) && h > Int32(0) && w <= Int32(8192) && h <= Int32(8192)) ||
        throw(ArgumentError("ev framebuffer size"))
    atlas = atlas_from_linear(atlas_bytes)
    input = InputState()
    input.mouse_x = -100.0f0
    input.mouse_y = -100.0f0
    ui = UIContext(atlas, input)
    app = BrewQuiverApp.AppState()
    return BQState(app, ui, DrawList(BQ_LIST_CAP), Framebuffer(Int(w), Int(h)), input, atlas, AppMetrics(),
                   LayerCache(Int(w), Int(h); cmd_cap = BQ_LIST_CAP),
                   true, true, MODE_FULL, InRing(), false, BACKEND_CPU, GpuExportBuffer(), false, true,
                   IDLE_FULL, false,
                   w, h, 1.0f0, 1.0f0)
end

function _clear_oneshot!(inp::InputState)::Nothing
    inp.mouse_clicked = false
    inp.last_key = Int32(0)
    inp.key_mod = UInt16(0)
    inp.text_len = Int32(0)
    inp.wheel_y = 0.0f0
    inp.wheel_x = 0.0f0
    inp.text_edit_updated = false
    return nothing
end

function _step_render!(st::BQState, dt::Float32)::Nothing
    w = Float32(st.css_w)
    h = Float32(st.css_h)
    BrewQuiverApp.render!(st.list, st.app, st.ui, w, h, st.metrics)
    _scale_list!(st.list, st.sx, st.sy)
    _clear_oneshot!(st.input)
    return nothing
end

function bq_frame(st::BQState, dt::Float32)::Int32
    idle_ring = st.ring.n == Int32(0)
    hold = st.draw == BACKEND_GL && st.idle != IDLE_FULL &&
        dt == 0.0f0 && idle_ring && st.gl_latched
    if hold
        st.last_mode = MODE_STILL
        st.changed = false
        return Int32(st.list.count)
    end
    drain_ring!(st.ring, st, dt)
    if st.draw == BACKEND_GL
        st.last_mode = MODE_FULL
        st.changed = true
        st.gl_latched = true
        return Int32(st.list.count)
    end
    _raster!(st)
    return Int32(st.list.count)
end

function bq_set_draw(st::BQState, backend::Int32)::Int32
    next = backend == BACKEND_GL ? BACKEND_GL : BACKEND_CPU
    if st.draw != next
        st.present_synced = false
        st.pix_sent = false
        st.gl_latched = false
    end
    st.draw = next
    return next
end

bq_draw(st::BQState)::Int32 = st.draw

function bq_set_idle(st::BQState, mode::Int32)::Int32
    st.idle = idle_code(mode)
    return st.idle
end

function _atlas_nbytes(st::BQState)::Int32
    n = length(gpu_atlas_pixels(st.atlas))
    (n < 1 || n > 32 * 1024 * 1024) && return Int32(0)
    return Int32(n)
end

bq_atlas_len(st::BQState)::Int32 = _atlas_nbytes(st)

function bq_export(st::BQState)::Int32
    st.draw == BACKEND_GL || return Int32(0)
    w = Int32(st.fb.width)
    h = Int32(st.fb.height)
    n = gpu_export_frame!(st.gpu, st.list, st.atlas, w, h, w, h, _bg(st), true)
    (n >= GPU_EXPORT_HEADER_BYTES && n <= Int32(32 * 1024 * 1024)) || return Int32(0)
    gpu_validate_buffer(st.gpu.bytes, Int(n)) || return Int32(0)
    np = st.pix_sent ? Int32(0) : _atlas_nbytes(st)
    np == Int32(0) && !st.pix_sent && return Int32(0)
    total = Int(n) + Int(np)
    total > 32 * 1024 * 1024 && return Int32(0)
    WasmTarget.linear_mem_ensure!(Int32(total))
    WasmTarget.linear_mem_copy_u8!(Int32(0), st.gpu.bytes, n)
    if np != Int32(0)
        WasmTarget.linear_mem_copy_u8!(n, gpu_atlas_pixels(st.atlas), np)
        st.pix_sent = true
    end
    return n
end

@inline function _rgba(p::UInt32)::UInt32
    return (p & 0xff00ff00) | ((p >> 16) & 0x000000ff) | ((p & 0x000000ff) << 16)
end

@inline function _store_px!(px::Vector{UInt32}, i::Int)::Nothing
    WasmTarget.linear_mem_store_i32!(Int32((i - 1) * 4), reinterpret(Int32, _rgba(px[i])))
    return nothing
end

function _blit_full!(px::Vector{UInt32})::Nothing
    n = length(px)
    @inbounds for i in 1:n
        _store_px!(px, i)
    end
    return nothing
end

function _blit_rect!(px::Vector{UInt32}, w::Int, r::Strata.ClipRect)::Nothing
    x0 = Int(r.x0)
    x1 = Int(r.x1)
    y0 = Int(r.y0)
    y1 = Int(r.y1)
    (x0 >= x1 || y0 >= y1) && return nothing
    @inbounds for y in y0:(y1 - 1)
        o = y * w
        for x in (x0 + 1):x1
            _store_px!(px, o + x)
        end
    end
    return nothing
end

function _present_trailer!(npx::Int, count::Int32, cache::LayerCache)::Nothing
    base = Int32(npx * 4)
    WasmTarget.linear_mem_store_i32!(base, count)
    count <= Int32(0) && return nothing
    off = base + Int32(4)
    rects = cache.dirty_rects
    @inbounds for j in 1:Int(count)
        r = rects[j]
        WasmTarget.linear_mem_store_i32!(off, r.x0)
        WasmTarget.linear_mem_store_i32!(off + Int32(4), r.y0)
        WasmTarget.linear_mem_store_i32!(off + Int32(8), r.x1 - r.x0)
        WasmTarget.linear_mem_store_i32!(off + Int32(12), r.y1 - r.y0)
        off += Int32(16)
    end
    return nothing
end

function _present!(st::BQState)::Int32
    px = st.fb.pixels
    n = length(px)
    mode = st.last_mode
    cache = st.cache
    WasmTarget.linear_mem_ensure!(Int32(n * 4 + 4 + 24 * 16))
    if st.present_synced && mode == MODE_STILL
        _present_trailer!(n, Int32(0), cache)
        return MODE_STILL
    end
    nd = cache.last_dirty_rects
    if st.present_synced && mode == MODE_DIRTY && nd > Int32(0)
        w = Int(st.fb.width)
        @inbounds for j in 1:Int(nd)
            _blit_rect!(px, w, cache.dirty_rects[j])
        end
        _present_trailer!(n, nd, cache)
        return MODE_DIRTY
    end
    _blit_full!(px)
    st.present_synced = true
    _present_trailer!(n, Int32(-1), cache)
    return mode
end

function bq_blit(st::BQState)::Int32
    px = st.fb.pixels
    n = length(px)
    WasmTarget.linear_mem_ensure!(Int32(n * 4))
    _blit_full!(px)
    return Int32(n)
end

bq_present(st::BQState)::Int32 = _present!(st)

# ---- files: the host gives and takes the text of a file --------------------------------------------------

"Opens the quiver whose file has the text `json` (a JavaScript string); 1 if it opened, else 0 (the status bar says why)."
function bq_open(st::BQState, json::WasmTarget.WasmExternRef)::Int32
    return bq_open_text(st, WasmTarget.from_js_string(json))
end

function bq_open_text(st::BQState, json::String)::Int32
    q = try
        readjson(Quiver, IOBuffer(json))
    catch
        st.app.message = NO_TEXT
        return Int32(0)
    end
    BrewQuiverApp.adopt!(st.app, Session(q))
    return Int32(1)
end

"Imports the BeerJSON recipe whose document has the text `json` (a JavaScript string): at once if it holds one, else the window asks which; 1 if it did either, else 0 (the status bar says why)."
function bq_import(st::BQState, json::WasmTarget.WasmExternRef)::Int32
    return BrewQuiverApp.import_beerjson_text!(st.app, WasmTarget.from_js_string(json)) ? Int32(1) : Int32(0)
end

# the file the user asked for (1 open, 2 save, 3 import BeerJSON; 4 the units changed), once: the host answers it
function bq_file_request(st::BQState)::Int32
    r = st.app.file_request
    st.app.file_request = :none
    return r === :open ? Int32(1) : (r === :save ? Int32(2) : (r === :import ? Int32(3) : (r === :prefs ? Int32(4) : (r === :link ? Int32(5) : Int32(0)))))
end

# `text` as UTF-8 after the framebuffer in linear memory (the host reads it from `bq_save_base`): its length in bytes
function _write_text!(st::BQState, text::String)::Int32
    n = Int32(ncodeunits(text))
    base = bq_save_base(st)
    WasmTarget.linear_mem_ensure!(base + n)
    for i in 1:Int(n)
        WasmTarget.linear_mem_store_u8!(base + Int32(i - 1), codeunit(text, i))
    end
    return n
end

# the text of the quiver as a file: its length in bytes, 0 if there is no quiver. The session counts as saved: the host
# hands the file to the user.
function bq_save(st::BQState)::Int32
    s = st.app.session
    s === nothing && return Int32(0)
    n = _write_text!(st, BrewQuiverUICore.quiver_text(s))
    BrewQuiverUICore.mark_saved!(s)
    BrewQuiverApp.refresh!(st.app)
    return n
end

# the units the user chose, as the indices of the choices of each role, in the order of `unit_choices`: "1,4,2,..."; the
# host keeps the text in the browser's storage (see `bq_set_prefs`)
function bq_prefs(st::BQState)::Int32
    io = IOBuffer()
    first = true
    for c in BrewQuiverUICore.unit_choices(st.app.prefs)
        first || write(io, ',')
        first = false
        print(io, c.chosen)
    end
    return _write_text!(st, String(take!(io)))
end

# the units from the text of `bq_prefs` (a text that does not fit leaves what it does not fit as it was)
function bq_set_prefs(st::BQState, text::WasmTarget.WasmExternRef)::Int32
    s = WasmTarget.from_js_string(text)
    p = st.app.prefs
    k = 0
    i = 1
    n = ncodeunits(s)
    for c in BrewQuiverUICore.unit_choices(p)
        k += 1
        v = 0
        while i <= n && codeunit(s, i) != 0x2c
            d = Int(codeunit(s, i)) - 48
            (0 <= d <= 9) && (v = v * 10 + d)
            i += 1
        end
        i += 1
        1 <= v <= length(c.choices) && (p = BrewQuiverUICore.with_unit(p, c.role, v))
    end
    st.app.prefs = p
    st.app.session === nothing || (BrewQuiverUICore.set_units!(st.app.session, p); BrewQuiverApp.refresh!(st.app))
    return Int32(k)
end

bq_save_base(st::BQState)::Int32 = Int32(length(st.fb.pixels) * 4 + 4 + 24 * 16)

function web_reserve(nbytes::Int32)::Int32
    return WasmTarget.linear_mem_ensure!(nbytes)
end

include("shims/input.jl")
include("dpr.jl")

end
