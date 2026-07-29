using Test
using AcrobotMIL

@testset "AcrobotMIL" begin
    result = simulate(MILConfig(duration=0.1, dt=0.001))
    @test length(result.time) == 101
    @test all(isfinite, result.theta1)
    @test all(isfinite, result.theta2)
    @test maximum(abs, result.tau1) <= 200.0
    @test maximum(abs, result.tau2) <= 200.0
    @test_throws ArgumentError simulate(MILConfig(duration=0.0))
end
