using Test
using Strata
using BrewQuiverApp

@testset "BrewQuiverApp" begin
    @testset "a frame renders headless on the CPU" begin
        st = BrewQuiverApp.AppState()
        a = BrewQuiverApp.snapshot(st; width = 640, height = 360)
        b = BrewQuiverApp.snapshot(st; width = 640, height = 360)
        @test a.pixels == b.pixels                       # deterministic
        blank = Framebuffer(640, 360)
        clear!(blank, dark_theme().bg)
        @test a.pixels != blank.pixels                   # something was drawn
    end

    @testset "the desktop entry runs headless with the CPU backend" begin
        rc = BrewQuiverApp.run(nothing; backend = Strata.BACKEND_CPU,
                               args = ["--headless", "--backend=cpu", "--frames=3"])
        @test rc == 0
    end
end
