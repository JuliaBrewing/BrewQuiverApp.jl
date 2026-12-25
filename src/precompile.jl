# What is compiled when the package is: opening a quiver, brewing it, building the view model,
# selecting and drawing frames. Without it the first use of each of these costs seconds (the
# first `open_session` alone, nearly ten), and the window freezes on them.

@setup_workload begin
    fixture = joinpath(pkgdir(@__MODULE__), "test", "data", "single_batch.quiver.json")
    if isfile(fixture)
        @compile_workload begin
            st = AppState(fixture)
            # every kind of node and of arrow, so each kind of detail is compiled
            for i in eachindex(st.model.nodes)
                select_node!(st, i)
            end
            for i in eachindex(st.model.arrows)
                select_arrow!(st, i)
            end
            select_node!(st, 0)
            snapshot(st; width = 960, height = 600)
        end
    end
end
