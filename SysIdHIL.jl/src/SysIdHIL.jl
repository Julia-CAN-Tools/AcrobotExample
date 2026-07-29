module SysIdHIL

import CANInterface as CI
import J1939Parser as CP
import SysId as SI
import SystemSimulator as SS

include("catalogs.jl")
include("watchdog.jl")
include("system.jl")
include("runtime.jl")

export TORQUE_CMD_MESSAGES,
       STATE_OUTPUT_MESSAGES,
       SequenceWatchdog,
       SysIdSystem,
       SysIdHILConfig,
       build_runtime,
       prepare_safe_output!,
       safe_shutdown!,
       run!

end
