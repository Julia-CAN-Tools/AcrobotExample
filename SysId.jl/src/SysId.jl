module SysId

import Base: step

include("signals.jl")
include("excitation.jl")

export AbstractSignal, SineSignal, ChirpSignal, StepSignal, PulseSignal,
       evaluate,
       TorqueCommand, Excitation, excite!, zero_torque!, reset!, step, step!

end
