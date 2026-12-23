# Model adapters and deterministic simulation factories.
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
function make_controller(bus,c;source=:plant_state,age=typemax(UInt64))
    excitation = SI.Excitation(tau1_signal=c.tau1_signal,tau2_signal=c.tau2_signal,
                           torque_limit=c.torque_limit)
    model = Exciter(excitation,0.)
    rt = SimulationRuntime(model,bus,:excitation,(source,),:controller_command,c.dt;max_age_ns=age)
    submit!(rt,Request(bus.session,:excitation,1,:start))
    function control(k,t)
        model.time = t
        tick!(rt,k,t)
    end
end
function make_plant(bus,c;source=:controller_command,age=typemax(UInt64))
    integrator = AS.init_integrator(state=c.initial_state,parameters=c.parameters,dt=c.dt)
    rt = SimulationRuntime(Plant(integrator),bus,:plant,(source,),:plant_state,c.dt;max_age_ns=age)
    submit!(rt,Request(bus.session,:plant,1,:start))
    copyto!(rt.outputs.values,integrator.u)
    require_ok(publish!(rt.writer,rt.outputs,0,0.))
    (k,t,next) -> tick!(rt,k,t;output_step=k+1,output_time=next)
end
