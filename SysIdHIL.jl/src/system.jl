const CachedSignal = Union{
    Nothing,
    SI.SineSignal,
    SI.ChirpSignal,
    SI.StepSignal,
    SI.PulseSignal,
}

struct SignalParamSlots
    type::Int
    amplitude::Int
    frequency::Int
    phase::Int
    offset::Int
    f_start::Int
    f_end::Int
    sweep_duration::Int
    step_time::Int
    pulse_start::Int
    pulse_width::Int
end

struct SysIdSlots
    theta1::Int
    theta2::Int
    omega1::Int
    omega2::Int
    tau1::Int
    tau2::Int
    torque_limit::Int
    parameter_fault::Int
    faulted::Int
end

mutable struct SysIdSystem <: SS.AbstractSystem
    parameter_names::Vector{String}
    initial_values::Dict{String,Float64}
    lifecycle::SS.SystemLifecycle
    lifecycle_slots::Union{SS.LifecycleSlots,Nothing}
    signal_slots::Vector{SignalParamSlots}
    slots::Union{SysIdSlots,Nothing}
    signals::Vector{CachedSignal}
    command::SI.TorqueCommand
    input_sequence::Union{Threads.Atomic{UInt64},Nothing}
    watchdog::SequenceWatchdog
    model_time::Float64
end

function _signal_defaults(prefix::String)
    return Dict{String,Float64}(
        "$(prefix)_type" => 0.0,
        "$(prefix)_amplitude" => 0.0,
        "$(prefix)_frequency" => 1.0,
        "$(prefix)_phase" => 0.0,
        "$(prefix)_offset" => 0.0,
        "$(prefix)_f_start" => 0.1,
        "$(prefix)_f_end" => 5.0,
        "$(prefix)_sweep_duration" => 10.0,
        "$(prefix)_step_time" => 0.0,
        "$(prefix)_pulse_start" => 0.0,
        "$(prefix)_pulse_width" => 1.0,
    )
end

function _signal_names(prefix::String)
    return String[
        "$(prefix)_type", "$(prefix)_amplitude", "$(prefix)_frequency",
        "$(prefix)_phase", "$(prefix)_offset", "$(prefix)_f_start",
        "$(prefix)_f_end", "$(prefix)_sweep_duration", "$(prefix)_step_time",
        "$(prefix)_pulse_start", "$(prefix)_pulse_width",
    ]
end

function SysIdSystem(; watchdog_timeout::Real=0.05)
    values = Dict{String,Float64}(
        "duration" => 30.0,
        "running" => 0.0,
        "start_cmd" => 0.0,
        "stop_cmd" => 0.0,
        "elapsed" => 0.0,
        "torque_limit" => 200.0,
        "parameter_fault" => 0.0,
        "faulted" => 0.0,
    )
    names = [
        "elapsed", "duration", "running", "start_cmd", "stop_cmd",
        "torque_limit", "parameter_fault", "faulted",
    ]
    for prefix in ("Tau1", "Tau2")
        merge!(values, _signal_defaults(prefix))
        append!(names, _signal_names(prefix))
    end
    values["Tau1_type"] = 2.0
    values["Tau1_amplitude"] = 2.0
    values["Tau1_sweep_duration"] = 30.0
    values["Tau2_type"] = 1.0
    values["Tau2_amplitude"] = 1.0
    values["Tau2_frequency"] = 0.5
    return SysIdSystem(
        names,
        values,
        SS.SystemLifecycle(),
        nothing,
        SignalParamSlots[],
        nothing,
        CachedSignal[nothing, nothing],
        SI.TorqueCommand(),
        nothing,
        SequenceWatchdog(watchdog_timeout),
        0.0,
    )
end

SS.parameter_names(system::SysIdSystem) = copy(system.parameter_names)

function SS.monitor_parameter_names(system::SysIdSystem)
    readonly = ("running", "elapsed", "parameter_fault", "faulted")
    return String[name for name in system.parameter_names if !(name in readonly)]
end

function SS.initialize_parameters!(system::SysIdSystem, params)
    for name in system.parameter_names
        params[name] = system.initial_values[name]
    end
    return nothing
end

function _bind_signal(params, prefix::String)
    return SignalParamSlots(
        SS.signal_slot(params, "$(prefix)_type"),
        SS.signal_slot(params, "$(prefix)_amplitude"),
        SS.signal_slot(params, "$(prefix)_frequency"),
        SS.signal_slot(params, "$(prefix)_phase"),
        SS.signal_slot(params, "$(prefix)_offset"),
        SS.signal_slot(params, "$(prefix)_f_start"),
        SS.signal_slot(params, "$(prefix)_f_end"),
        SS.signal_slot(params, "$(prefix)_sweep_duration"),
        SS.signal_slot(params, "$(prefix)_step_time"),
        SS.signal_slot(params, "$(prefix)_pulse_start"),
        SS.signal_slot(params, "$(prefix)_pulse_width"),
    )
end

function SS.bind!(system::SysIdSystem, runtime)
    system.lifecycle_slots = SS.bind_lifecycle(runtime.params)
    system.signal_slots = [
        _bind_signal(runtime.params, "Tau1"),
        _bind_signal(runtime.params, "Tau2"),
    ]
    system.slots = SysIdSlots(
        SS.signal_slot(runtime.inputs, "state.Theta1"),
        SS.signal_slot(runtime.inputs, "state.Theta2"),
        SS.signal_slot(runtime.inputs, "state.Omega1"),
        SS.signal_slot(runtime.inputs, "state.Omega2"),
        SS.signal_slot(runtime.outputs, "cmd.Tau1"),
        SS.signal_slot(runtime.outputs, "cmd.Tau2"),
        SS.signal_slot(runtime.params, "torque_limit"),
        SS.signal_slot(runtime.params, "parameter_fault"),
        SS.signal_slot(runtime.params, "faulted"),
    )
    index = findfirst(state -> state.config.name == :state, runtime.io_states)
    index === nothing && throw(ArgumentError("SysId requires :state input"))
    system.input_sequence = runtime.io_states[index].input_seq
    return nothing
end

function _valid_signal_parameters(params, slots::SignalParamSlots)
    signal_type = params[slots.type]
    values = (
        signal_type, params[slots.amplitude], params[slots.frequency],
        params[slots.phase], params[slots.offset], params[slots.f_start],
        params[slots.f_end], params[slots.sweep_duration],
        params[slots.step_time], params[slots.pulse_start],
        params[slots.pulse_width],
    )
    all(isfinite, values) || return false
    isinteger(signal_type) && 0.0 <= signal_type <= 4.0 || return false
    params[slots.frequency] >= 0.0 || return false
    params[slots.f_start] >= 0.0 || return false
    params[slots.f_end] >= 0.0 || return false
    params[slots.sweep_duration] > 0.0 || return false
    params[slots.pulse_width] > 0.0 || return false
    return true
end

function _signal_from_slots(params, slots::SignalParamSlots)
    signal_type = round(Int, params[slots.type])
    if signal_type == 1
        return SI.SineSignal(
            amplitude=params[slots.amplitude],
            frequency=params[slots.frequency],
            phase=params[slots.phase],
            offset=params[slots.offset],
        )
    elseif signal_type == 2
        return SI.ChirpSignal(
            amplitude=params[slots.amplitude],
            f_start=params[slots.f_start],
            f_end=params[slots.f_end],
            duration=params[slots.sweep_duration],
            offset=params[slots.offset],
        )
    elseif signal_type == 3
        return SI.StepSignal(
            amplitude=params[slots.amplitude],
            step_time=params[slots.step_time],
            offset=params[slots.offset],
        )
    elseif signal_type == 4
        return SI.PulseSignal(
            amplitude=params[slots.amplitude],
            pulse_start=params[slots.pulse_start],
            pulse_width=params[slots.pulse_width],
            offset=params[slots.offset],
        )
    end
    return nothing
end

function SS.valid_monitor_parameters(system::SysIdSystem, params)
    limit = params[system.slots.torque_limit]
    0.0 < limit <= 200.0 || return false
    for slots in system.signal_slots
        _valid_signal_parameters(params, slots) || return false
    end
    return true
end

function SS.parameters_updated!(system::SysIdSystem, params)
    slots = system.slots
    limit = params[slots.torque_limit]
    valid = isfinite(limit) && 0.0 < limit <= 200.0
    @inbounds for signal_slots in system.signal_slots
        valid &= _valid_signal_parameters(params, signal_slots)
    end
    if valid
        @inbounds for index in eachindex(system.signal_slots)
            system.signals[index] =
                _signal_from_slots(params, system.signal_slots[index])
        end
        params[slots.parameter_fault] = 0.0
    else
        params[slots.parameter_fault] = 1.0
    end
    return nothing
end

function prepare_safe_output!(system::SysIdSystem, outputs)
    SI.zero_torque!(system.command)
    slots = system.slots
    outputs[slots.tau1] = 0.0
    outputs[slots.tau2] = 0.0
    return nothing
end

function _finite_state(system::SysIdSystem, inputs)
    slots = system.slots
    return isfinite(inputs[slots.theta1]) &&
           isfinite(inputs[slots.theta2]) &&
           isfinite(inputs[slots.omega1]) &&
           isfinite(inputs[slots.omega2])
end

function SS.control_step!(system::SysIdSystem, inputs, outputs, params, dt)
    slots = system.slots
    if !isfinite(dt) || dt <= 0.0
        params[slots.faulted] = 1.0
        prepare_safe_output!(system, outputs)
        return nothing
    end
    event = SS.update_lifecycle!(system.lifecycle, params, system.lifecycle_slots, dt)
    event == :started && SS.parameters_updated!(system, params)
    system.model_time += dt
    sequence = system.input_sequence === nothing ?
               UInt64(0) : system.input_sequence[]
    observe!(system.watchdog, sequence, system.model_time)

    if !system.lifecycle.active ||
       !is_fresh(system.watchdog, system.model_time) ||
       params[slots.parameter_fault] >= 1.0 ||
       params[slots.faulted] >= 1.0 ||
       !_finite_state(system, inputs)
        prepare_safe_output!(system, outputs)
        return nothing
    end

    SI.excite!(
        system.command,
        system.signals[1],
        system.signals[2],
        system.lifecycle.elapsed;
        torque_limit=params[slots.torque_limit],
    )
    outputs[slots.tau1] = system.command.Tau1
    outputs[slots.tau2] = system.command.Tau2
    return nothing
end
