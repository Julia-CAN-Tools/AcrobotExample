Base.@kwdef struct AcrobotParameters
    m1::Float64 = 1.0
    m2::Float64 = 1.0
    l1::Float64 = 1.0
    l2::Float64 = 1.0
    lc1::Float64 = 0.5
    lc2::Float64 = 0.5
    I1::Float64 = 0.0833
    I2::Float64 = 0.0833
    g::Float64 = 9.81
    b1::Float64 = 0.1
    b2::Float64 = 0.1
end

AcrobotState(; theta1=0.0, theta2=0.0, omega1=0.0, omega2=0.0) =
    ComponentVector(
        theta1=Float64(theta1),
        theta2=Float64(theta2),
        omega1=Float64(omega1),
        omega2=Float64(omega2),
    )

Base.@kwdef mutable struct TorqueInput
    Tau1::Float64 = 0.0
    Tau2::Float64 = 0.0
end

mutable struct AcrobotModel
    parameters::AcrobotParameters
    torque::TorqueInput
end

AcrobotModel(;
    parameters::AcrobotParameters=AcrobotParameters(),
    torque::TorqueInput=TorqueInput(),
) = AcrobotModel(parameters, torque)

"""
    derivatives(state, model)

Double-pendulum equations in SI units. Angles are measured from the hanging
equilibrium.
"""
function derivatives(state, model::AcrobotModel)
    p = model.parameters
    torque = model.torque
    delta = state.theta2 - state.theta1
    cos_delta = cos(delta)
    sin_delta = sin(delta)

    M11 = p.m1 * p.lc1^2 + p.m2 * p.l1^2 + p.I1
    M12 = p.m2 * p.l1 * p.lc2 * cos_delta
    M22 = p.m2 * p.lc2^2 + p.I2

    h = p.m2 * p.l1 * p.lc2 * sin_delta
    rhs1 = torque.Tau1 + h * state.omega2^2 -
           (p.m1 * p.lc1 + p.m2 * p.l1) * p.g * sin(state.theta1) -
           p.b1 * state.omega1
    rhs2 = torque.Tau2 - h * state.omega1^2 -
           p.m2 * p.lc2 * p.g * sin(state.theta2) -
           p.b2 * state.omega2

    determinant = M11 * M22 - M12^2
    abs(determinant) > eps(Float64) ||
        throw(DomainError(determinant, "singular acrobot mass matrix"))

    alpha1 = (M22 * rhs1 - M12 * rhs2) / determinant
    alpha2 = (-M12 * rhs1 + M11 * rhs2) / determinant
    return (
        theta1=state.omega1,
        theta2=state.omega2,
        omega1=alpha1,
        omega2=alpha2,
    )
end

function dynamics!(rate, state, model::AcrobotModel, _time)
    value = derivatives(state, model)
    rate.theta1 = value.theta1
    rate.theta2 = value.theta2
    rate.omega1 = value.omega1
    rate.omega2 = value.omega2
    return nothing
end

function total_energy(state, parameters::AcrobotParameters)
    theta1 = state.theta1
    theta2 = state.theta2
    omega1 = state.omega1
    omega2 = state.omega2

    vx1 = parameters.lc1 * cos(theta1) * omega1
    vy1 = parameters.lc1 * sin(theta1) * omega1
    vx2 = parameters.l1 * cos(theta1) * omega1 +
          parameters.lc2 * cos(theta2) * omega2
    vy2 = parameters.l1 * sin(theta1) * omega1 +
          parameters.lc2 * sin(theta2) * omega2

    kinetic = 0.5 * parameters.m1 * (vx1^2 + vy1^2) +
              0.5 * parameters.I1 * omega1^2 +
              0.5 * parameters.m2 * (vx2^2 + vy2^2) +
              0.5 * parameters.I2 * omega2^2

    y1 = -parameters.lc1 * cos(theta1)
    y2 = -parameters.l1 * cos(theta1) -
         parameters.lc2 * cos(theta2)
    potential = parameters.m1 * parameters.g * (y1 + parameters.lc1) +
                parameters.m2 * parameters.g *
                (y2 + parameters.l1 + parameters.lc2)
    return kinetic + potential
end
