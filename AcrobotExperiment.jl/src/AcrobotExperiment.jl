module AcrobotExperiment
using SystemSimulator
using SRTExperiments
import SRTExperiments
import SRTLogger, SRTMonitor, SRTCANGateway
import AcrobotPlant as AS
import SysId as SI

import J1939Parser as CP
include("catalogs.jl")

include("SignalContract.jl")

include("Models.jl")

function simulate(;mode=:mil,duration=30.,dt=0.001,torque_limit=200.,
                  initial_state=AS.AcrobotState(theta1=1.,theta2=0.5),
                  parameters=AS.AcrobotParameters(),
                  tau1_signal=SI.ChirpSignal(amplitude=2.,f_start=0.1,f_end=5.,duration=30.),
                  tau2_signal=SI.SineSignal(amplitude=1.,frequency=0.5),timeout=60.,logfile=nothing,monitor_port=0,observe=nothing,clock_policy=:floor,can_dt=0.01)
    mode == :vcan && throw(ArgumentError("use independent deployment model and gateway processes for virtual CAN"))
    isfinite(duration) && duration>0 && isfinite(dt) && dt>0 || throw(ArgumentError("time"))
    0 < torque_limit <= 200 || throw(ArgumentError("torque limit"))
    settings = (;dt,torque_limit,initial_state,parameters,tau1_signal,tau2_signal)
    clock = experiment_clock(duration,dt;policy=clock_policy)
    entry = "using AcrobotExperiment; AcrobotExperiment.SRTExperiments.controller_process(AcrobotExperiment.make_controller)"
    logdir = normpath(joinpath(@__DIR__,"../../logs"))
    run_experiment(REGISTRY,clock,settings,make_plant,make_controller,entry;
                   mode,dt,logdir,state_catalog=STATE_OUTPUT_MESSAGES,
                   command_catalog=TORQUE_CMD_MESSAGES,limits=(-torque_limit,torque_limit),can_dt,
                   timeout,logfile,monitor_port,observe)
end
include("Deployment.jl")
include("DeploymentServices.jl")
end
