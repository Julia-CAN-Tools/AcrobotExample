#!/usr/bin/env julia

using SRTBonito

const SIGNAL_TYPES = [
    ("Off", 0.0),
    ("Sine", 1.0),
    ("Chirp", 2.0),
    ("Step", 3.0),
    ("Pulse", 4.0),
]

const SIGNAL_SLIDER_DEFS = [
    ("amplitude", "Amplitude", 0.0, 10.0, 0.1, 1.0),
    ("offset", "Offset", -5.0, 5.0, 0.1, 0.0),
    ("frequency", "Frequency [Hz]", 0.01, 20.0, 0.01, 1.0),
    ("phase", "Phase [rad]", -3.14, 3.14, 0.01, 0.0),
    ("f_start", "f_start [Hz]", 0.01, 10.0, 0.01, 0.1),
    ("f_end", "f_end [Hz]", 0.1, 20.0, 0.1, 5.0),
    ("sweep_duration", "Sweep duration [s]", 1.0, 120.0, 1.0, 30.0),
    ("step_time", "Step time [s]", 0.0, 60.0, 0.5, 0.0),
    ("pulse_start", "Pulse start [s]", 0.0, 60.0, 0.5, 0.0),
    ("pulse_width", "Pulse width [s]", 0.1, 30.0, 0.1, 1.0),
]

const SIGNAL_PREFIXES = ["Tau1", "Tau2"]
const SIGNAL_DEFAULT_OVERRIDES = Dict(
    "Tau1" => Dict(
        "type" => 2.0,
        "amplitude" => 2.0,
        "f_start" => 0.1,
        "f_end" => 5.0,
        "sweep_duration" => 30.0,
    ),
    "Tau2" => Dict(
        "type" => 1.0,
        "amplitude" => 1.0,
        "frequency" => 0.5,
        "phase" => 0.0,
    ),
)

function sysid_param_builder(widget_values::Dict{String,Float64})
    params = Dict{String,Float64}()
    for prefix in SIGNAL_PREFIXES
        params["$(prefix)_type"] =
            get(widget_values, "$(prefix)_type", 0.0)
        for (suffix, _...) in SIGNAL_SLIDER_DEFS
            key = "$(prefix)_$(suffix)"
            params[key] = get(widget_values, key, 0.0)
        end
    end
    params["duration"] = get(widget_values, "duration", 30.0)
    params["torque_limit"] = get(widget_values, "torque_limit", 200.0)
    return params
end

params = ParamDef[]
for prefix in SIGNAL_PREFIXES
    defaults = get(SIGNAL_DEFAULT_OVERRIDES, prefix, Dict{String,Any}())
    push!(params, ParamDef(
        key="$(prefix)_type",
        label="$prefix type",
        kind=:dropdown,
        options=SIGNAL_TYPES,
        default=get(defaults, "type", 0.0),
        group=prefix,
    ))
    for (suffix, label, lo, hi, step, default) in SIGNAL_SLIDER_DEFS
        push!(params, ParamDef(
            key="$(prefix)_$(suffix)",
            label=label,
            min=lo,
            max=hi,
            step=step,
            default=get(defaults, suffix, default),
            group=prefix,
        ))
    end
end
push!(params, ParamDef(
    key="duration",
    label="Duration [s]",
    min=1.0,
    max=300.0,
    step=1.0,
    default=30.0,
    group="Experiment",
))
push!(params, ParamDef(
    key="torque_limit",
    label="Torque limit [N·m]",
    min=0.1,
    max=200.0,
    step=0.1,
    default=200.0,
    group="Experiment",
))

config = AppConfig(
    title = "SysIdHIL",
    port = 8060,
    stream_port = 9201,
    param_port = 9200,
    param_builder = sysid_param_builder,
    params = params,
    plots = [
        PlotDef(graph_id="graph-excitation", title="Excitation Signals", traces=[
            TraceDef(signal="cmd.Tau1", label="τ₁ [N·m]"),
            TraceDef(signal="cmd.Tau2", label="τ₂ [N·m]"),
        ], yaxis="Torque [N·m]"),
        PlotDef(graph_id="graph-angles", title="Joint Angles", traces=[
            TraceDef(signal="state.Theta1", label="θ₁ [rad]"),
            TraceDef(signal="state.Theta2", label="θ₂ [rad]"),
        ], yaxis="Angle [rad]"),
        PlotDef(graph_id="graph-velocities", title="Joint Velocities", traces=[
            TraceDef(signal="state.Omega1", label="ω₁ [rad/s]"),
            TraceDef(signal="state.Omega2", label="ω₂ [rad/s]"),
        ], yaxis="Angular Velocity [rad/s]"),
        PlotDef(
            graph_id="graph-io-cross",
            title="I/O Cross-Plot (τ₁ vs θ₁)",
            traces=[
                TraceDef(signal="state.Theta1", label="τ₁ vs θ₁", mode=:scatter),
            ],
            xaxis="τ₁ [N·m]",
            yaxis="θ₁ [rad]",
            x_signal="cmd.Tau1",
        ),
    ],
)

server = serve_app(config)
wait(server)
