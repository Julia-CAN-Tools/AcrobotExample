Base.@kwdef struct SysIdHILConfig
    state_interface::String = "vcan2"
    torque_interface::String = "vcan0"
    dt_ms::Int = 10
    logfile::String = joinpath(
        @__DIR__,
        "..",
        "..",
        "logs",
        "SysIdHILLog.csv",
    )
    monitor::Bool = true
    monitor_host::String = "0.0.0.0"
    parameter_port::Int = 9200
    stream_port::Int = 9201
    watchdog_timeout::Float64 = 0.05
end

function _monitor_config(config::SysIdHILConfig)
    config.monitor || return nothing
    return SS.MonitorConfig(config.monitor_host, config.parameter_port, config.stream_port;
        batch_size=10,
        metadata=Dict(
            "elapsed" => (unit="s",),
            "duration" => (unit="s",),
            "torque_limit" => (unit="N·m", max=200.0),
        ),
    )
end

function build_runtime(config::SysIdHILConfig=SysIdHILConfig())
    mkpath(dirname(config.logfile))
    state_io = SS.CanIO(
        CI.SocketCanDriver(config.state_interface),
        STATE_OUTPUT_MESSAGES,
        typeof(STATE_OUTPUT_MESSAGES[1])[],
    )
    command_io = SS.CanIO(
        CI.SocketCanDriver(config.torque_interface),
        typeof(TORQUE_CMD_MESSAGES[1])[],
        deepcopy(TORQUE_CMD_MESSAGES),
    )
    monitor = _monitor_config(config)
    runtime = SS.SystemRuntime(
        SS.SystemConfig(
            config.dt_ms,
            [
                SS.IOConfig(:state, state_io, 256, SS.IO_MODE_READONLY),
                SS.IOConfig(:cmd, command_io, 256, SS.IO_MODE_WRITEONLY),
            ],
            config.logfile,
            monitor,
        ),
        SS.StopSignal(),
        SysIdSystem(watchdog_timeout=config.watchdog_timeout),
    )
    return (; runtime, state_io, command_io)
end

function safe_shutdown!(runtime, config::SysIdHILConfig=SysIdHILConfig())
    prepare_safe_output!(runtime.system, runtime.outputs)
    SS.stop!(runtime)
    driver = CI.SocketCanDriver(config.torque_interface)
    try
        zero_io = SS.CanIO(
            driver,
            typeof(TORQUE_CMD_MESSAGES[1])[],
            deepcopy(TORQUE_CMD_MESSAGES),
        )
        SS.encode_and_write!(
            zero_io,
            Dict{String,Float64}("Tau1" => 0.0, "Tau2" => 0.0),
        )
    finally
        CI.close(driver)
    end
    return nothing
end

function run!(config::SysIdHILConfig=SysIdHILConfig())
    runtime = build_runtime(config).runtime
    @info "Starting SysIdHIL" dt_ms=config.dt_ms parameter_port=config.parameter_port stream_port=config.stream_port
    SS.start!(runtime)
    try
        while !SS.stop_requested(runtime.stop_signal)
            sleep(1.0)
        end
    catch error
        error isa InterruptException || rethrow(error)
    finally
        try
            safe_shutdown!(runtime, config)
        catch error
            @error "Failed to publish final zero-torque command" exception=(error, catch_backtrace())
            rethrow(error)
        end
    end
    return runtime
end
