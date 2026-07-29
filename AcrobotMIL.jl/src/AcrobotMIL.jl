module AcrobotMIL

import AcrobotPlant as AS
import GLMakie as GL
import SysId as SI

include("simulation.jl")
include("plotting.jl")

export MILConfig, MILResult, simulate, plot_result, save_plot

end
