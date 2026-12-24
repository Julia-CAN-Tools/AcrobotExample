using Test, AcrobotExperiment
import AcrobotPlant as AS
import SysId as SI
include("reference_trajectory.jl")
@testset "Acrobot trajectory" begin
    for dt in (0.001,0.01), torque_limit in (0.1,200.)
        ref = simulate(MILConfig(;duration=0.2,dt,torque_limit))
        result = AcrobotExperiment.simulate(;duration=0.2,dt,torque_limit)
        @test result.time == ref.time
        @test result.samples[1:4,1] == [ref.theta1[1],ref.theta2[1],ref.omega1[1],ref.omega2[1]]
        @test result.samples[5:6,:] ≈ permutedims(hcat(ref.tau1,ref.tau2))
        @test all(diff(Int.(result.releases)) .> 0)
        @test all(isfinite,result.samples)
    end
    sil = AcrobotExperiment.simulate(mode=:sil,duration=0.2)
    @test size(sil.samples) == (6,201)
    @test all(isfinite,sil.samples)
    @test all(diff(Int.(sil.releases)) .> 0)
end

@testset "Offline CAN" begin
    result = AcrobotExperiment.simulate(mode=:offline_can,duration=0.2,dt=0.01)
    @test all(isfinite,result.samples)
    @test size(result.samples,2) == 21
    @test_throws ArgumentError AcrobotExperiment.simulate(mode=:physical)
end
