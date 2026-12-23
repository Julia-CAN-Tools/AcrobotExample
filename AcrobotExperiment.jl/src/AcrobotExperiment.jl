module AcrobotExperiment
using SystemSimulator
import SRTLogger, SRTMonitor, SRTCANGateway
import AcrobotPlant as AS
import SysId as SI

import J1939Parser as CP
include("catalogs.jl")
include("OfflineCAN.jl")
include("Telemetry.jl")

include("SignalContract.jl")

include("Models.jl")

function simulate(;mode=:mil,duration=30.,dt=0.001,torque_limit=200.,
                  initial_state=AS.AcrobotState(theta1=1.,theta2=0.5),
                  parameters=AS.AcrobotParameters(),
                  tau1_signal=SI.ChirpSignal(amplitude=2.,f_start=0.1,f_end=5.,duration=30.),
                  tau2_signal=SI.SineSignal(amplitude=1.,frequency=0.5),timeout=60.,logfile=nothing,monitor_port=0)
    mode == :vcan && throw(ArgumentError("use independent deployment model and gateway processes for virtual CAN"))
    isfinite(duration) && duration>0 && isfinite(dt) && dt>0 || throw(ArgumentError("time"))
    0 < torque_limit <= 200 || throw(ArgumentError("torque limit"))
    settings = (;dt,torque_limit,initial_state,parameters,tau1_signal,tau2_signal)
    clock = collect(range(0.;step=Float64(dt),length=floor(Int,duration/dt)+1))
    entry = "using AcrobotExperiment, SystemSimulator; worker(AcrobotExperiment.make_controller)"
    logdir = normpath(joinpath(@__DIR__,"../../logs"))
    with_telemetry(REGISTRY,clock,dt,logdir;logfile,monitor_port) do telemetry
        if mode == :offline_can
            return offline_can(REGISTRY,clock,settings,make_plant,make_controller,
                                STATE_OUTPUT_MESSAGES,TORQUE_CMD_MESSAGES,(-torque_limit,torque_limit);telemetry)
        end
        lockstep(REGISTRY,clock,settings,make_plant,make_controller,entry;mode,timeout,telemetry)
    end
end
include("Deployment.jl")
include("DeploymentServices.jl")
end
