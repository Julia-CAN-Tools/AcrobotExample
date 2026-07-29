# SysIdHIL instructions

This package owns the SysId SystemSimulator, CAN, TCP monitor, and Bonito
integration. Preserve CAN IDs/scaling, the 100 Hz cadence, ports 9200/9201, and
UI port 8060. All inactive, stale-state, invalid-input, fault, and shutdown paths
must publish zero bounded torque. Physical HIL requires explicit approval.
