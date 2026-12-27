# What of the app compiles: probes of its state and model, before the web entry.
using WasmTarget, BrewQuiverApp, BrewQuiverUICore, BrewQuiver
const A = BrewQuiverApp
const SINGLE_BATCH = let io = IOBuffer()
    writejson(io, template("single batch")); String(take!(io))
end
session_of(json::String) = Session(readjson(Quiver, IOBuffer(json)))

a_model(json::String) = Float64(length(A.AppState(session_of(json)).model.nodes))

mkpath(joinpath(@__DIR__, "build"))
function try_probe(name, f, argtypes)
    t = @elapsed r = try
        bytes = WasmTarget.compile([WasmTarget.Entry(f, argtypes)]; config = WasmTarget.Config(exception_mode = :control))
        "OK $(length(bytes)) bytes"
    catch e
        (write(joinpath(@__DIR__, "build", name * ".rejection.txt"), sprint(showerror, e)); "FAIL, see wasm/build/" * name * ".rejection.txt")
    end
    println(rpad(name, 12), round(t; digits = 1), " s  ", r)
end
for name in ARGS
    f = getfield(Main, Symbol(name))
    try_probe(name, f, (String,))
end
