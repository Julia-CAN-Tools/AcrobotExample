# AcrobotPlantHIL

SystemSimulator and SocketCAN adapter for the framework-independent
`AcrobotPlant` plant. It receives torque on `vcan0`, publishes state on `vcan2`,
and exposes monitor ports 9100/9101.

Use `../scripts/run-acrobot-hil.sh` to start the complete virtual loop.

## TCP monitor

The plant publishes the latest sample.
The control period remains 10 ms. Upgrade the simulator and dashboard together
on the existing ports. Both require SRT monitor protocol 2. External clients
must read the session schema and acknowledge results by checking the reply
to each parameter patch or command. Use the full-rate log for analysis
when telemetry samples are missing.
