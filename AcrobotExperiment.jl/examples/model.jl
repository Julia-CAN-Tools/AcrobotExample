# The model process loads only the model adapters and the bus/runtime.
module DeploymentModel
using SystemSimulator
import SRTExperiments
import AcrobotPlant as AS
import SysId as SI
include("../src/SignalContract.jl")
include("../src/Models.jl")
include("../src/Deployment.jl")
end
