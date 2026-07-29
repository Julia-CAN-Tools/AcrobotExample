# AcrobotMIL instructions

This package composes `AcrobotPlant` and `SysId` directly and owns GLMakie
plotting. Do not add CAN, SystemSimulator, TCP, or Bonito dependencies. Keep
simulations deterministic and validate all timing, state, and command inputs.
