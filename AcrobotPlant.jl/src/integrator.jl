function init_integrator(;
    state=AcrobotState(),
    torque::TorqueInput=TorqueInput(),
    parameters::AcrobotParameters=AcrobotParameters(),
    tspan::Tuple{<:Real,<:Real}=(0.0, Inf),
    dt::Real=0.001,
)
    step_size = Float64(dt)
    isfinite(step_size) && step_size > 0.0 ||
        throw(ArgumentError("dt must be finite and positive"))
    model = AcrobotModel(
        parameters,
        TorqueInput(Tau1=torque.Tau1, Tau2=torque.Tau2),
    )
    problem = ODEProblem(
        dynamics!,
        copy(state),
        (Float64(tspan[1]), Float64(tspan[2])),
        model,
    )
    return init(
        problem,
        RK4();
        dt=step_size,
        adaptive=false,
        save_everystep=false,
    )
end

set_torque!(integrator, torque::TorqueInput) =
    set_torque!(integrator, torque.Tau1, torque.Tau2)

function set_torque!(integrator, tau1::Real, tau2::Real)
    integrator.p.torque.Tau1 = Float64(tau1)
    integrator.p.torque.Tau2 = Float64(tau2)
    u_modified!(integrator, true)
    return integrator
end

function set_parameters!(integrator, parameters::AcrobotParameters)
    integrator.p.parameters = parameters
    u_modified!(integrator, true)
    return integrator
end

function reset!(integrator, state; time::Real=integrator.t)
    reinit!(integrator, state; t0=Float64(time), erase_sol=true)
    return integrator
end
