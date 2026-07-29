#!/usr/bin/env julia

using SRTBonito

config = AppConfig(
    title = "AcrobotPlantHIL",
    port = 8050,
    stream_port = 9101,
    param_port = 9100,
    include_reset = true,
    extra_params = Dict("n_substeps" => 10.0),
    params = [
        ParamDef(key="m1", label="m1 [kg]", min=0.1, max=10.0, step=0.1, default=1.0, group="Parameters"),
        ParamDef(key="m2", label="m2 [kg]", min=0.1, max=10.0, step=0.1, default=1.0, group="Parameters"),
        ParamDef(key="l1", label="l1 [m]", min=0.1, max=5.0, step=0.1, default=1.0, group="Parameters"),
        ParamDef(key="l2", label="l2 [m]", min=0.1, max=5.0, step=0.1, default=1.0, group="Parameters"),
        ParamDef(key="lc1", label="lc1 [m]", min=0.05, max=2.5, step=0.05, default=0.5, group="Parameters"),
        ParamDef(key="lc2", label="lc2 [m]", min=0.05, max=2.5, step=0.05, default=0.5, group="Parameters"),
        ParamDef(key="I1", label="I1 [kg*m²]", min=0.001, max=5.0, step=0.001, default=0.0833, group="Parameters"),
        ParamDef(key="I2", label="I2 [kg*m²]", min=0.001, max=5.0, step=0.001, default=0.0833, group="Parameters"),
        ParamDef(key="g", label="g [m/s²]", min=0.01, max=20.0, step=0.01, default=9.81, group="Parameters"),
        ParamDef(key="b1", label="b1 [N·m·s/rad]", min=0.0, max=5.0, step=0.01, default=0.1, group="Parameters"),
        ParamDef(key="b2", label="b2 [N·m·s/rad]", min=0.0, max=5.0, step=0.01, default=0.1, group="Parameters"),
        ParamDef(key="theta1_0", label="θ₁₀ [rad]", min=-3.14, max=3.14, step=0.01, default=1.0, group="Initial Conditions"),
        ParamDef(key="theta2_0", label="θ₂₀ [rad]", min=-3.14, max=3.14, step=0.01, default=0.5, group="Initial Conditions"),
        ParamDef(key="omega1_0", label="ω₁₀ [rad/s]", min=-10.0, max=10.0, step=0.1, default=0.0, group="Initial Conditions"),
        ParamDef(key="omega2_0", label="ω₂₀ [rad/s]", min=-10.0, max=10.0, step=0.1, default=0.0, group="Initial Conditions"),
        ParamDef(key="duration", label="Duration [s]", min=1.0, max=600.0, step=1.0, default=300.0, group="Experiment"),
    ],
    plots = [
        PlotDef(graph_id="graph-angles", title="Joint Angles", traces=[
            TraceDef(signal="can_state.Theta1", label="θ₁"),
            TraceDef(signal="can_state.Theta2", label="θ₂"),
        ], yaxis="Angle [rad]"),
        PlotDef(graph_id="graph-velocities", title="Joint Velocities", traces=[
            TraceDef(signal="can_state.Omega1", label="ω₁"),
            TraceDef(signal="can_state.Omega2", label="ω₂"),
        ], yaxis="Angular Velocity [rad/s]"),
        PlotDef(graph_id="graph-torques", title="Applied Torques", traces=[
            TraceDef(signal="can_torque.Tau1", label="τ₁"),
            TraceDef(signal="can_torque.Tau2", label="τ₂"),
        ], yaxis="Torque [N·m]"),
        PlotDef(
            graph_id="graph-phase",
            title="Phase Portrait",
            traces=[
                TraceDef(signal="can_state.Theta1", label="Link 1", mode=:scatter),
                TraceDef(signal="can_state.Theta2", label="Link 2", mode=:scatter),
            ],
            xaxis="Angular Velocity [rad/s]",
            yaxis="Angle [rad]",
            x_signal="can_state.Omega1",
        ),
    ],
)

server = serve_app(config)
wait(server)
