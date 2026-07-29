function plot_result(result::MILResult)
    figure = GL.Figure(size=(1000, 800))

    angle_axis = GL.Axis(
        figure[1, 1],
        title="Joint angles",
        xlabel="Time [s]",
        ylabel="Angle [rad]",
    )
    GL.lines!(angle_axis, result.time, result.theta1; label="θ₁")
    GL.lines!(angle_axis, result.time, result.theta2; label="θ₂")
    GL.axislegend(angle_axis)

    velocity_axis = GL.Axis(
        figure[2, 1],
        title="Joint velocities",
        xlabel="Time [s]",
        ylabel="Angular velocity [rad/s]",
    )
    GL.lines!(velocity_axis, result.time, result.omega1; label="ω₁")
    GL.lines!(velocity_axis, result.time, result.omega2; label="ω₂")
    GL.axislegend(velocity_axis)

    torque_axis = GL.Axis(
        figure[3, 1],
        title="Excitation torque",
        xlabel="Time [s]",
        ylabel="Torque [N·m]",
    )
    GL.lines!(torque_axis, result.time, result.tau1; label="τ₁")
    GL.lines!(torque_axis, result.time, result.tau2; label="τ₂")
    GL.axislegend(torque_axis)
    return figure
end

function save_plot(path::AbstractString, result::MILResult)
    figure = plot_result(result)
    GL.save(path, figure)
    return path
end
