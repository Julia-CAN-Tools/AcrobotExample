using Test
using SysIdHIL
import SystemSimulator as SS

struct MemoryIO <: SS.AbstractIO
    inputs::Vector{String}
    outputs::Vector{String}
end

SS.raw_payload_type(::Type{MemoryIO}) = Nothing
SS.input_signal_names(io::MemoryIO) = copy(io.inputs)
SS.output_signal_names(io::MemoryIO) = copy(io.outputs)

function step!(runtime, dt)
    SS.control_step!(runtime.system, runtime.inputs, runtime.outputs, runtime.params, dt)
end

test_logfile() = joinpath(
    @__DIR__,
    "..",
    "..",
    "logs",
    "SysIdHILTest-$(getpid())-$(time_ns()).csv",
)

@testset "Sequence watchdog" begin
    watchdog = SequenceWatchdog(0.05)
    SysIdHIL.observe!(watchdog, UInt64(0), 0.0)
    @test !SysIdHIL.is_fresh(watchdog, 0.0)
    SysIdHIL.observe!(watchdog, UInt64(2), 0.01)
    @test SysIdHIL.is_fresh(watchdog, 0.05)
    @test !SysIdHIL.is_fresh(watchdog, 0.07)
end

@testset "SysIdHIL safety adapter" begin
    logfile = test_logfile()
    runtime = SS.SystemRuntime(
        SS.SystemConfig(
            10,
            [
                SS.IOConfig(:state, MemoryIO(["Theta1", "Theta2", "Omega1", "Omega2"], String[]), 16, SS.IO_MODE_READONLY),
                SS.IOConfig(:cmd, MemoryIO(String[], ["Tau1", "Tau2"]), 16, SS.IO_MODE_WRITEONLY),
            ],
            logfile,
        ),
        SS.StopSignal(),
        SysIdSystem(),
    )
    runtime.params["Tau1_type"] = 3.0
    runtime.params["Tau1_amplitude"] = 500.0
    runtime.params["Tau1_step_time"] = 0.0
    runtime.params["Tau2_type"] = 0.0
    runtime.params["start_cmd"] += 1.0
    SS.parameters_updated!(runtime.system, runtime.params)
    runtime.io_states[1].input_seq[] = UInt64(2)
    step!(runtime, 0.01)
    @test runtime.outputs["cmd.Tau1"] == 200.0
    @test runtime.outputs["cmd.Tau2"] == 0.0

    for _ in 1:6
        step!(runtime, 0.01)
    end
    @test runtime.outputs["cmd.Tau1"] == 0.0
    @test runtime.outputs["cmd.Tau2"] == 0.0

    @test SS.valid_monitor_parameters(runtime.system, runtime.params)
    runtime.params["torque_limit"] = 201.0
    @test !SS.valid_monitor_parameters(runtime.system, runtime.params)
    runtime.params["torque_limit"] = Inf
    @test !SS.valid_monitor_parameters(runtime.system, runtime.params)
    SS.parameters_updated!(runtime.system, runtime.params)
    @test runtime.params["parameter_fault"] == 1.0
    runtime.io_states[1].input_seq[] += UInt64(2)
    step!(runtime, 0.01)
    @test runtime.outputs["cmd.Tau1"] == 0.0

    step!(runtime, 0.0)
    @test runtime.params["faulted"] == 1.0
    @test runtime.outputs["cmd.Tau1"] == 0.0

    close(runtime.logger.filehandle)
    rm(logfile; force=true)
end

@testset "TCP monitor configuration" begin
    cfg = SysIdHIL.SysIdHILConfig()
    monitor = SysIdHIL._monitor_config(cfg)
    @test cfg.dt_ms == 10
    @test (monitor.in_port, monitor.out_port) == (9200, 9201)
    @test monitor.batch_size == 10
    @test SysIdHIL._monitor_config(SysIdHIL.SysIdHILConfig(monitor=false)) === nothing
end
