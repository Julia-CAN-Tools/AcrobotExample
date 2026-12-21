using Test
using AcrobotPlantHIL
import AcrobotPlant as AP
import SystemSimulator as SS

struct MemoryIO <: SS.AbstractIO
    inputs::Vector{String}
    outputs::Vector{String}
end

SS.raw_payload_type(::Type{MemoryIO}) = Nothing
SS.input_signal_names(io::MemoryIO) = copy(io.inputs)
SS.output_signal_names(io::MemoryIO) = copy(io.outputs)

function hil_step!(runtime, dt)
    SS.control_step!(runtime.system, runtime.inputs, runtime.outputs, runtime.params, dt)
end

test_logfile() = joinpath(
    @__DIR__,
    "..",
    "..",
    "logs",
    "AcrobotPlantHILTest-$(getpid())-$(time_ns()).csv",
)

@testset "AcrobotPlantHIL adapter" begin
    logfile = test_logfile()
    runtime = SS.SystemRuntime(
        SS.SystemConfig(
            10,
            [
                SS.IOConfig(:can_torque, MemoryIO(["Tau1", "Tau2"], String[]), 16, SS.IO_MODE_READONLY),
                SS.IOConfig(:can_state, MemoryIO(String[], ["Theta1", "Theta2", "Omega1", "Omega2"]), 16, SS.IO_MODE_WRITEONLY),
            ],
            logfile,
        ),
        SS.StopSignal(),
        AcrobotPlantSystem(),
    )
    runtime.inputs["can_torque.Tau1"] = 1.0
    runtime.inputs["can_torque.Tau2"] = -0.5
    hil_step!(runtime, 0.01)

    direct = AP.init_integrator(
        state=AP.AcrobotState(theta1=1.0, theta2=0.5),
        torque=AP.TorqueInput(Tau1=1.0, Tau2=-0.5),
        dt=0.001,
    )
    for _ in 1:10
        AP.step!(direct)
    end
    @test runtime.outputs["can_state.Theta1"] ≈ direct.u.theta1 atol=1e-10
    @test runtime.outputs["can_state.Theta2"] ≈ direct.u.theta2 atol=1e-10
    @test all(isfinite, runtime.outputs.values)

    @test SS.valid_monitor_parameters(runtime.system, runtime.params)
    runtime.params["m1"] = -1.0
    @test !SS.valid_monitor_parameters(runtime.system, runtime.params)
    SS.parameters_updated!(runtime.system, runtime.params)
    @test runtime.params["m1"] == 1.0
    @test runtime.params["parameter_fault"] == 1.0

    runtime.inputs["can_torque.Tau1"] = Inf
    hil_step!(runtime, 0.01)
    @test all(isfinite, runtime.outputs.values)

    runtime.inputs["can_torque.Tau1"] = 0.0
    hil_step!(runtime, 0.01)
    @test @allocated(hil_step!(runtime, 0.01)) == 0
    close(runtime.logger.filehandle)
    rm(logfile; force=true)
end

@testset "TCP monitor configuration" begin
    cfg = AcrobotPlantHIL.PlantHILConfig()
    monitor = AcrobotPlantHIL._monitor_config(cfg)
    @test cfg.dt_ms == 10
    @test (monitor.in_port, monitor.out_port) == (9100, 9101)
    @test monitor.batch_size == 1
    @test AcrobotPlantHIL._monitor_config(AcrobotPlantHIL.PlantHILConfig(monitor=false)) === nothing
end
