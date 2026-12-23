# Independent direct-integration oracle for trajectory regression tests.
# Kept in tests only; production simulation uses the signal-bus runtime.
Base.@kwdef struct MILConfig
    duration::Float64 = 30.0
    dt::Float64 = 0.001
    torque_limit::Float64 = 200.0
    initial_state = AS.AcrobotState(theta1=1.0, theta2=0.5)
    parameters::AS.AcrobotParameters = AS.AcrobotParameters()
    tau1_signal::Union{Nothing,SI.AbstractSignal} =
        SI.ChirpSignal(amplitude=2.0, f_start=0.1, f_end=5.0, duration=30.0)
    tau2_signal::Union{Nothing,SI.AbstractSignal} =
        SI.SineSignal(amplitude=1.0, frequency=0.5)
end

struct MILResult
    time::Vector{Float64}
    theta1::Vector{Float64}
    theta2::Vector{Float64}
    omega1::Vector{Float64}
    omega2::Vector{Float64}
    tau1::Vector{Float64}
    tau2::Vector{Float64}
end

function _validate(config::MILConfig)
    isfinite(config.duration) && config.duration > 0.0 ||
        throw(ArgumentError("duration must be finite and positive"))
    isfinite(config.dt) && config.dt > 0.0 ||
        throw(ArgumentError("dt must be finite and positive"))
    isfinite(config.torque_limit) && config.torque_limit > 0.0 ||
        throw(ArgumentError("torque_limit must be finite and positive"))
    length(config.initial_state) == 4 ||
        throw(ArgumentError("initial_state must contain four values"))
    all(isfinite, config.initial_state) ||
        throw(ArgumentError("initial_state must be finite"))
    return nothing
end

function simulate(config::MILConfig=MILConfig())
    _validate(config)
    sample_count = floor(Int, config.duration / config.dt) + 1
    time = collect(range(0.0; step=config.dt, length=sample_count))
    theta1 = Vector{Float64}(undef, sample_count)
    theta2 = similar(theta1)
    omega1 = similar(theta1)
    omega2 = similar(theta1)
    tau1 = similar(theta1)
    tau2 = similar(theta1)
    integrator = AS.init_integrator(
        state=config.initial_state,
        parameters=config.parameters,
        dt=config.dt,
    )
    excitation = SI.Excitation(
        tau1_signal=config.tau1_signal,
        tau2_signal=config.tau2_signal,
        torque_limit=config.torque_limit,
    )

    @inbounds for index in eachindex(time)
        state = integrator.u
        command = SI.step(excitation, time[index])
        theta1[index] = state.theta1
        theta2[index] = state.theta2
        omega1[index] = state.omega1
        omega2[index] = state.omega2
        tau1[index] = command.Tau1
        tau2[index] = command.Tau2
        index == sample_count && continue
        AS.set_torque!(integrator, command.Tau1, command.Tau2)
        AS.step!(integrator)
        all(isfinite, integrator.u) ||
            throw(ErrorException("non-finite plant state at t=$(time[index])"))
    end
    return MILResult(time, theta1, theta2, omega1, omega2, tau1, tau2)
end
