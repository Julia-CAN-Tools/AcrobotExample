# SysIdHIL

SystemSimulator and SocketCAN adapter for framework-independent `SysId`.
It reads acrobot state from `vcan2`, writes bounded torque commands on `vcan0`,
and exposes monitor ports 9200/9201. A 50 ms state watchdog forces zero torque
when state frames become stale.

Use `../scripts/run-acrobot-hil.sh` to start the complete virtual loop.
