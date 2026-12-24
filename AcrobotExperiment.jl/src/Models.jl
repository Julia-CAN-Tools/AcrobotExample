# Model adapters and simulation factories.
mutable struct Exciter <: AbstractSystem
    source::SI.Excitation
    time::Float64
end
function SystemSimulator.control_step!(e::Exciter,x,u,params,dt)
    s = e.source
    cmd = SI.excite!(s.command,s.tau1_signal,s.tau2_signal,e.time;torque_limit=s.torque_limit)
    u[1],u[2] = cmd.Tau1,cmd.Tau2
    e.time += dt
    nothing
end
struct Plant{I} <: AbstractSystem
    integrator::I
end
function SystemSimulator.control_step!(p::Plant,u,x,params,dt)
    AS.set_torque!(p.integrator,u[1],u[2])
    AS.step!(p.integrator)
    copyto!(x.values,p.integrator.u)
    nothing
end

make_controller(c) = Exciter(SI.Excitation(tau1_signal=c.tau1_signal,
    tau2_signal=c.tau2_signal,torque_limit=c.torque_limit),0.)
make_plant(c) = Plant(AS.init_integrator(state=c.initial_state,parameters=c.parameters,dt=c.dt))
