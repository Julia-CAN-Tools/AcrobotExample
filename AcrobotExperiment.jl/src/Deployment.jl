# A simulated plant can safely advance with zero actuation when its peer is
# absent or stale. This also bootstraps the two hosts without a step barrier.
# The controller has no fallback and publishes invalid zero when state is lost.
function SystemSimulator.fallback_inputs!(::Plant, inputs)
    fill!(inputs, 0.0)
    true
end

function run_model!(bus,role; stop=()->false, kwargs...)
    runtime = build_model(bus,role;kwargs...)
    require_start = submit!(runtime,Request(bus.session,runtime.target,1,:start))
    require_start == :pending || error("could not start model")
    result = SystemSimulator.run!(runtime;stop)
    runtime.fault && error("model runtime faulted")
    result
end

function build_model(bus,role; dt=0.01, torque_limit=200.,
                     initial_state=AS.AcrobotState(theta1=1.,theta2=0.5),
                     parameters=AS.AcrobotParameters(),
                     tau1_signal=SI.ChirpSignal(amplitude=2.,f_start=0.1,f_end=5.,duration=30.),
                     tau2_signal=SI.SineSignal(amplitude=1.,frequency=0.5))
    output,input = role_groups(role)
    dt == 0.01 || throw(ArgumentError("deployment uses the 100 Hz CAN catalog"))
    0 < torque_limit <= 200 || throw(ArgumentError("torque limit"))
    if role == :plant
        model = Plant(AS.init_integrator(state=initial_state,parameters=parameters,dt=dt))
        target = :plant
    else
        model = Exciter(SI.Excitation(;tau1_signal,tau2_signal,torque_limit),0.)
        target = :excitation
    end
    SimulationRuntime(model,bus,target,(input,),output,dt;max_age_ns=50_000_000)
end
