# SysIdHIL

SystemSimulator and SocketCAN adapter for framework-independent `SysId`.
It reads acrobot state from `vcan2`, writes bounded torque commands on `vcan0`,
and exposes monitor ports 9200/9201. A 50 ms state watchdog forces zero torque
when state frames become stale.

Use `../scripts/run-acrobot-hil.sh` to start the complete virtual loop.

## TCP monitor

SysId groups ten consecutive 10 ms samples per full frame (100 ms).
The control period remains 10 ms. Upgrade the simulator and dashboard together
on the existing ports. Both require SRT monitor protocol 2. External clients
must read the session schema and acknowledge results by checking the reply
to each parameter patch or command. Use the full-rate log for analysis
when telemetry samples are missing.
