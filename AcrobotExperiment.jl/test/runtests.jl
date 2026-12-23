using Test, AcrobotExperiment
import AcrobotPlant as AS
import SysId as SI
include("reference_trajectory.jl")
@testset "Acrobot trajectory" begin
    for dt in (0.001,0.01), torque_limit in (0.1,200.)
        ref = simulate(MILConfig(;duration=0.2,dt,torque_limit))
        result = AcrobotExperiment.simulate(;duration=0.2,dt,torque_limit)
        @test result.time == ref.time
        @test result.samples == permutedims(hcat(ref.theta1,ref.theta2,ref.omega1,ref.omega2,ref.tau1,ref.tau2))
    end
    @test AcrobotExperiment.simulate(mode=:sil,duration=0.2) ==
          AcrobotExperiment.simulate(duration=0.2)
end

@testset "Offline CAN" begin
    result = AcrobotExperiment.simulate(mode=:offline_can,duration=0.2,dt=0.01)
    @test all(isfinite,result.samples)
    @test size(result.samples,2) == 21
    @test_throws ArgumentError AcrobotExperiment.simulate(mode=:physical)
end
