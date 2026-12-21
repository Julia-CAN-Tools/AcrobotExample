struct PlantSlots
    tau1::Int
    tau2::Int
    theta1::Int
    theta2::Int
    omega1::Int
    omega2::Int
    m1::Int
    m2::Int
    l1::Int
    l2::Int
    lc1::Int
    lc2::Int
    I1::Int
    I2::Int
    g::Int
    b1::Int
    b2::Int
    n_substeps::Int
    theta1_0::Int
    theta2_0::Int
    omega1_0::Int
    omega2_0::Int
    reset::Int
    parameter_fault::Int
end

mutable struct AcrobotPlantSystem{I} <: SS.AbstractSystem
    parameter_names::Vector{String}
    initial_values::Dict{String,Float64}
    integrator::I
    parameters::AS.AcrobotParameters
    lifecycle::SS.SystemLifecycle
    lifecycle_slots::Union{SS.LifecycleSlots,Nothing}
    slots::Union{PlantSlots,Nothing}
end

function AcrobotPlantSystem(;
    parameters::AS.AcrobotParameters=AS.AcrobotParameters(),
)
    values = Dict{String,Float64}(
        "m1" => parameters.m1, "m2" => parameters.m2,
        "l1" => parameters.l1, "l2" => parameters.l2,
        "lc1" => parameters.lc1, "lc2" => parameters.lc2,
        "I1" => parameters.I1, "I2" => parameters.I2,
        "g" => parameters.g, "b1" => parameters.b1, "b2" => parameters.b2,
        "n_substeps" => 10.0,
        "theta1_0" => 1.0, "theta2_0" => 0.5,
        "omega1_0" => 0.0, "omega2_0" => 0.0,
        "reset" => 0.0, "parameter_fault" => 0.0,
        "start_cmd" => 1.0, "stop_cmd" => 0.0,
        "running" => 0.0, "elapsed" => 0.0, "duration" => 300.0,
    )
    names = [
        "m1", "m2", "l1", "l2", "lc1", "lc2", "I1", "I2", "g", "b1", "b2",
        "n_substeps", "theta1_0", "theta2_0", "omega1_0", "omega2_0",
        "reset", "parameter_fault",
        "start_cmd", "stop_cmd", "running", "elapsed", "duration",
    ]
    integrator = AS.init_integrator(
        state=AS.AcrobotState(theta1=1.0, theta2=0.5),
        parameters=parameters,
        dt=0.001,
    )
    return AcrobotPlantSystem(
        names,
        values,
        integrator,
        parameters,
        SS.SystemLifecycle(),
        nothing,
        nothing,
    )
end

SS.parameter_names(system::AcrobotPlantSystem) = copy(system.parameter_names)

function SS.monitor_parameter_names(system::AcrobotPlantSystem)
    readonly = ("running", "elapsed", "parameter_fault")
    return String[name for name in system.parameter_names if !(name in readonly)]
end

function SS.initialize_parameters!(system::AcrobotPlantSystem, params)
    for name in system.parameter_names
        params[name] = system.initial_values[name]
    end
    return nothing
end

function SS.bind!(system::AcrobotPlantSystem, runtime)
    system.lifecycle_slots = SS.bind_lifecycle(runtime.params)
    system.slots = PlantSlots(
        SS.signal_slot(runtime.inputs, "can_torque.Tau1"),
        SS.signal_slot(runtime.inputs, "can_torque.Tau2"),
        SS.signal_slot(runtime.outputs, "can_state.Theta1"),
        SS.signal_slot(runtime.outputs, "can_state.Theta2"),
        SS.signal_slot(runtime.outputs, "can_state.Omega1"),
        SS.signal_slot(runtime.outputs, "can_state.Omega2"),
        SS.signal_slot(runtime.params, "m1"),
        SS.signal_slot(runtime.params, "m2"),
        SS.signal_slot(runtime.params, "l1"),
        SS.signal_slot(runtime.params, "l2"),
        SS.signal_slot(runtime.params, "lc1"),
        SS.signal_slot(runtime.params, "lc2"),
        SS.signal_slot(runtime.params, "I1"),
        SS.signal_slot(runtime.params, "I2"),
        SS.signal_slot(runtime.params, "g"),
        SS.signal_slot(runtime.params, "b1"),
        SS.signal_slot(runtime.params, "b2"),
        SS.signal_slot(runtime.params, "n_substeps"),
        SS.signal_slot(runtime.params, "theta1_0"),
        SS.signal_slot(runtime.params, "theta2_0"),
        SS.signal_slot(runtime.params, "omega1_0"),
        SS.signal_slot(runtime.params, "omega2_0"),
        SS.signal_slot(runtime.params, "reset"),
        SS.signal_slot(runtime.params, "parameter_fault"),
    )
    return nothing
end

function _restore_parameters!(system::AcrobotPlantSystem, params)
    slots = system.slots
    p = system.parameters
    params[slots.m1] = p.m1
    params[slots.m2] = p.m2
    params[slots.l1] = p.l1
    params[slots.l2] = p.l2
    params[slots.lc1] = p.lc1
    params[slots.lc2] = p.lc2
    params[slots.I1] = p.I1
    params[slots.I2] = p.I2
    params[slots.g] = p.g
    params[slots.b1] = p.b1
    params[slots.b2] = p.b2
    return nothing
end

function _validated_parameters(system::AcrobotPlantSystem, params)
    slots = system.slots
    positive = (
        params[slots.m1], params[slots.m2], params[slots.l1], params[slots.l2],
        params[slots.lc1], params[slots.lc2], params[slots.I1], params[slots.I2],
        params[slots.g],
    )
    damping = (params[slots.b1], params[slots.b2])
    all(isfinite, positive) && all(>(0.0), positive) ||
        throw(ArgumentError("physical parameters must be finite and positive"))
    all(isfinite, damping) && all(>=(0.0), damping) ||
        throw(ArgumentError("damping must be finite and nonnegative"))
    return AS.AcrobotParameters(
        m1=positive[1], m2=positive[2], l1=positive[3], l2=positive[4],
        lc1=positive[5], lc2=positive[6], I1=positive[7], I2=positive[8],
        g=positive[9], b1=damping[1], b2=damping[2],
    )
end

function SS.valid_monitor_parameters(system::AcrobotPlantSystem, params)
    try
        _validated_parameters(system, params)
    catch err
        err isa ArgumentError || rethrow()
        return false
    end
    n = params[system.slots.n_substeps]
    isinteger(n) && 1 <= n < Float64(typemax(Int)) || return false
    return true
end

function SS.parameters_updated!(system::AcrobotPlantSystem, params)
    slots = system.slots
    try
        parameters = _validated_parameters(system, params)
        n_substeps = params[slots.n_substeps]
        isfinite(n_substeps) && n_substeps >= 1.0 && isinteger(n_substeps) ||
            throw(ArgumentError("n_substeps must be a positive integer"))
        system.parameters = parameters
        AS.set_parameters!(system.integrator, parameters)
        params[slots.parameter_fault] = 0.0
    catch
        _restore_parameters!(system, params)
        params[slots.n_substeps] = system.initial_values["n_substeps"]
        params[slots.parameter_fault] = 1.0
    end
    return nothing
end

function _initial_state(system::AcrobotPlantSystem, params)
    slots = system.slots
    values = (
        params[slots.theta1_0],
        params[slots.theta2_0],
        params[slots.omega1_0],
        params[slots.omega2_0],
    )
    all(isfinite, values) || return AS.AcrobotState()
    return AS.AcrobotState(
        theta1=values[1],
        theta2=values[2],
        omega1=values[3],
        omega2=values[4],
    )
end

function _reset!(system::AcrobotPlantSystem, params)
    AS.reset!(system.integrator, _initial_state(system, params))
    return nothing
end

function _finite_state(state)
    return isfinite(state.theta1) &&
           isfinite(state.theta2) &&
           isfinite(state.omega1) &&
           isfinite(state.omega2)
end

function _publish!(system::AcrobotPlantSystem, outputs)
    slots = system.slots
    state = system.integrator.u
    outputs[slots.theta1] = clamp(state.theta1, -30.0, 35.535)
    outputs[slots.theta2] = clamp(state.theta2, -30.0, 35.535)
    outputs[slots.omega1] = clamp(state.omega1, -300.0, 355.35)
    outputs[slots.omega2] = clamp(state.omega2, -300.0, 355.35)
    return nothing
end

function SS.control_step!(system::AcrobotPlantSystem, inputs, outputs, params, dt)
    slots = system.slots
    if !isfinite(dt) || dt <= 0.0
        _publish!(system, outputs)
        return nothing
    end
    event = SS.update_lifecycle!(system.lifecycle, params, system.lifecycle_slots, dt)
    event == :started && _reset!(system, params)
    if params[slots.reset] >= 1.0
        _reset!(system, params)
        params[slots.reset] = 0.0
    end
    if system.lifecycle.active
        tau1 = inputs[slots.tau1]
        tau2 = inputs[slots.tau2]
        safe_tau1 = isfinite(tau1) ? clamp(tau1, -200.0, 455.35) : 0.0
        safe_tau2 = isfinite(tau2) ? clamp(tau2, -200.0, 455.35) : 0.0
        AS.set_torque!(system.integrator, safe_tau1, safe_tau2)
        n_substeps = round(Int, params[slots.n_substeps])
        substep = dt / n_substeps
        for _ in 1:n_substeps
            AS.step!(system.integrator, substep, true)
        end
        _finite_state(system.integrator.u) || _reset!(system, params)
    end
    _publish!(system, outputs)
    return nothing
end
