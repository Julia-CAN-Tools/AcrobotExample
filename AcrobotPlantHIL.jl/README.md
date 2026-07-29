# AcrobotPlantHIL

SystemSimulator and SocketCAN adapter for the framework-independent
`AcrobotPlant` plant. It receives torque on `vcan0`, publishes state on `vcan2`,
and exposes monitor ports 9100/9101.

Use `../scripts/run-acrobot-hil.sh` to start the complete virtual loop.
