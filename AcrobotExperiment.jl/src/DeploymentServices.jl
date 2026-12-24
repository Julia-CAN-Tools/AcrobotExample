const COMMAND_CATALOG = TORQUE_CMD_MESSAGES
const DEFAULT_LIMITS = (-200.0,200.0)

gateway_routes(bus,role;limits=DEFAULT_LIMITS) =
    SRTExperiments.gateway_routes(bus,role;role_groups,state_catalog=STATE_OUTPUT_MESSAGES,
                                  command_catalog=COMMAND_CATALOG,limits)

run_gateway!(bus,role;limits=DEFAULT_LIMITS,kwargs...) =
    SRTExperiments.run_gateway!(bus,role;role_groups,state_catalog=STATE_OUTPUT_MESSAGES,
                                command_catalog=COMMAND_CATALOG,limits,kwargs...)
