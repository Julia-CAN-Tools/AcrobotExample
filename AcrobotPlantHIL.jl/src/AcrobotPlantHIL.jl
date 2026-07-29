module AcrobotPlantHIL

import AcrobotPlant as AS
import CANInterface as CI
import J1939Parser as CP
import SystemSimulator as SS

include("catalogs.jl")
include("system.jl")
include("runtime.jl")

export TORQUE_CMD_MESSAGES,
       STATE_OUTPUT_MESSAGES,
       AcrobotPlantSystem,
       PlantHILConfig,
       build_runtime,
       run!

end
