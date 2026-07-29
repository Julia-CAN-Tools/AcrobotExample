using Test
using AcrobotPlant

@testset "AcrobotPlant" begin
    state = AcrobotState(theta1=1, theta2=2, omega1=3, omega2=4)
    @test state.theta1 == 1.0
    @test state.omega2 == 4.0
    @test TorqueInput().Tau1 == 0.0

    model = AcrobotModel()
    equilibrium = derivatives(AcrobotState(), model)
    @test all(iszero, equilibrium)

    right = derivatives(AcrobotState(theta1=0.3), model)
    left = derivatives(AcrobotState(theta1=-0.3), model)
    @test right.omega1 < 0.0
    @test left.omega1 > 0.0

    integrator = init_integrator(
        state=AcrobotState(theta1=1.0, theta2=0.5),
        parameters=AcrobotParameters(b1=0.0, b2=0.0),
        dt=0.001,
    )
    initial_energy = total_energy(integrator.u, integrator.p.parameters)
    for _ in 1:10_000
        step!(integrator)
    end
    final_energy = total_energy(integrator.u, integrator.p.parameters)
    @test abs(final_energy - initial_energy) / abs(initial_energy) < 0.001

    set_torque!(integrator, 1.0, -1.0)
    @test integrator.p.torque.Tau1 == 1.0
    @test integrator.p.torque.Tau2 == -1.0
    @test_throws ArgumentError init_integrator(dt=0.0)
end
