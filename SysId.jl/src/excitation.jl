Base.@kwdef mutable struct TorqueCommand
    Tau1::Float64 = 0.0
    Tau2::Float64 = 0.0
end

Base.@kwdef mutable struct Excitation
    tau1_signal::Union{Nothing,AbstractSignal} = nothing
    tau2_signal::Union{Nothing,AbstractSignal} = nothing
    torque_limit::Float64 = 200.0
    time::Float64 = 0.0
    command::TorqueCommand = TorqueCommand()
end

function zero_torque!(command::TorqueCommand)
    command.Tau1 = 0.0
    command.Tau2 = 0.0
    return command
end

function _bounded_signal_value(signal, time::Float64, limit::Float64)
    signal === nothing && return 0.0
    value = evaluate(signal, time)
    return isfinite(value) ? clamp(value, -limit, limit) : 0.0
end

"""
    excite!(command, tau1_signal, tau2_signal, time; torque_limit=200)

Evaluate two system-identification excitation signals and write a finite,
bounded torque command.
"""
function excite!(
    command::TorqueCommand,
    tau1_signal::Union{Nothing,AbstractSignal},
    tau2_signal::Union{Nothing,AbstractSignal},
    time::Real;
    torque_limit::Real=200.0,
)
    t = Float64(time)
    limit = Float64(torque_limit)
    isfinite(t) || return zero_torque!(command)
    isfinite(limit) && limit > 0.0 ||
        throw(ArgumentError("torque_limit must be finite and positive"))
    command.Tau1 = _bounded_signal_value(tau1_signal, t, limit)
    command.Tau2 = _bounded_signal_value(tau2_signal, t, limit)
    return command
end

"""
    step(excitation, time=excitation.time)

Evaluate an excitation without changing its internal clock.
"""
function step(excitation::Excitation, time::Real=excitation.time)
    return excite!(
        TorqueCommand(),
        excitation.tau1_signal,
        excitation.tau2_signal,
        time;
        torque_limit=excitation.torque_limit,
    )
end

"""
    step!(excitation, dt)

Evaluate the excitation at its current time, then advance its clock by `dt`.
The returned command is owned by `excitation` and is reused on later steps.
"""
function step!(excitation::Excitation, dt::Real)
    step_size = Float64(dt)
    isfinite(step_size) && step_size >= 0.0 ||
        throw(ArgumentError("dt must be finite and nonnegative"))
    excite!(
        excitation.command,
        excitation.tau1_signal,
        excitation.tau2_signal,
        excitation.time;
        torque_limit=excitation.torque_limit,
    )
    excitation.time += step_size
    return excitation.command
end

function reset!(excitation::Excitation; time::Real=0.0)
    value = Float64(time)
    isfinite(value) ||
        throw(ArgumentError("time must be finite"))
    excitation.time = value
    zero_torque!(excitation.command)
    return excitation
end
