using Test
using SysId

@testset "SysId" begin
    @test evaluate(SineSignal(amplitude=2.0, frequency=0.0, offset=1.0), 0.0) == 1.0
    @test evaluate(StepSignal(amplitude=3.0, step_time=0.5, offset=1.0), 0.25) == 1.0
    @test evaluate(StepSignal(amplitude=3.0, step_time=0.5, offset=1.0), 0.75) == 4.0
    @test evaluate(PulseSignal(amplitude=5.0, pulse_start=1.0, pulse_width=0.5), 1.25) == 5.0
    @test isfinite(evaluate(ChirpSignal(), 0.5))

    command = TorqueCommand()
    excite!(
        command,
        StepSignal(amplitude=30.0),
        StepSignal(amplitude=-30.0),
        1.0;
        torque_limit=20.0,
    )
    @test command.Tau1 == 20.0
    @test command.Tau2 == -20.0

    excitation = Excitation(
        tau1_signal=StepSignal(amplitude=2.0),
        tau2_signal=SineSignal(amplitude=1.0, frequency=0.0),
        torque_limit=10.0,
    )
    @test step(excitation).Tau1 == 2.0
    @test excitation.time == 0.0
    @test step!(excitation, 0.01).Tau1 == 2.0
    @test excitation.time == 0.01
    reset!(excitation)
    @test excitation.time == 0.0
    @test excitation.command.Tau1 == 0.0

    @test_throws ArgumentError step!(excitation, -0.01)
    @test_throws ArgumentError excite!(
        command,
        nothing,
        nothing,
        1.0;
        torque_limit=0.0,
    )
end
