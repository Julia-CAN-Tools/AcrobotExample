module AcrobotPlant

using ComponentArrays: ComponentVector
using OrdinaryDiffEqLowOrderRK: RK4
using SciMLBase: ODEProblem, init, reinit!, step!, u_modified!

include("model.jl")
include("integrator.jl")

export AcrobotParameters,
       AcrobotState,
       TorqueInput,
       AcrobotModel,
       derivatives,
       dynamics!,
       total_energy,
       init_integrator,
       set_torque!,
       set_parameters!,
       reset!,
       step!

end
