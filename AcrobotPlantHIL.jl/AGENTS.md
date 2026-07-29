# AcrobotPlantHIL instructions

This package owns the acrobot plant's SystemSimulator, CAN, TCP monitor, and
Bonito integration. Preserve CAN IDs/scaling, the 100 Hz cadence, ports
9100/9101, and UI port 8050. Run only against interfaces verified as Linux
`vcan`; physical HIL requires explicit approval.
