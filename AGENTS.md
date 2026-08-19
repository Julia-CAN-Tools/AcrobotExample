# AcrobotExample Agent Instructions

These instructions apply to the entire `AcrobotExample` repository. Read a
package's own `AGENTS.md` before editing that package.

## Repository contents

| Package | Responsibility | Normal verification |
| --- | --- | --- |
| `AcrobotPlant.jl` | Framework-independent SciML plant | Offline unit tests |
| `SysId.jl` | Framework-independent excitation signals and step API | Offline unit tests |
| `AcrobotMIL.jl` | Direct plant/excitation simulation and GLMakie plots | Offline unit tests |
| `AcrobotPlantHIL.jl` | SystemSimulator/CAN plant adapter | Offline tests; verified-vcan integration |
| `SysIdHIL.jl` | SystemSimulator/CAN excitation adapter | Offline tests; verified-vcan integration |

The dependency direction is:

```text
AcrobotPlant + SysId <- AcrobotMIL
SRTCore/SystemSimulator + AcrobotPlant <- AcrobotPlantHIL
SRTCore/SystemSimulator + SysId <- SysIdHIL
SRTCore/UI/SRTBonito connects to HIL monitor sockets
```

`AcrobotPlant.jl` and `SysId.jl` must stay small and framework-independent.
They must not contain CAN, SystemSimulator, TCP, Bonito, logging, launchers, or
HIL parameter-slot code. `AcrobotMIL.jl` owns GLMakie plotting.

## Change discipline

1. Inspect repository status, the nearest `AGENTS.md`, and relevant entrypoints.
2. Preserve unrelated and pre-existing changes.
3. Keep relative `[sources]` paths to sibling `../SRTCore` packages.
4. Update all affected consumers when changing signals, parameters, or APIs.
5. Do not edit generated logs, plots, coverage, caches, or build output.
6. Do not commit, push, configure remotes, or rewrite history unless requested.

All runtime and test logger files must be created under repository-level
`logs/`. Do not restore package-local log paths.

## Offline verification

```bash
julia --project=AcrobotPlant.jl AcrobotPlant.jl/test/runtests.jl
julia --project=SysId.jl SysId.jl/test/runtests.jl
julia --project=AcrobotMIL.jl AcrobotMIL.jl/test/runtests.jl
julia --project=AcrobotPlantHIL.jl AcrobotPlantHIL.jl/test/runtests.jl
julia --project=SysIdHIL.jl SysIdHIL.jl/test/runtests.jl
```

## Integration contract

| Process | Receive | Transmit | Cadence | Monitor | UI |
| --- | --- | --- | --- | --- | --- |
| `AcrobotPlantHIL` | `vcan0` torque | `vcan2` state | 100 Hz | 9100/9101 | 8050 |
| `SysIdHIL` | `vcan2` state | `vcan0` torque | 100 Hz | 9200/9201 | 8060 |

Do not silently change CAN IDs/scaling, cadence, ports, torque limits, lifecycle
defaults, watchdog timeout, or monitor protocol order.

Check prerequisites without launching:

```bash
./scripts/run-acrobot-hil.sh --check
```

Start the verified virtual loop with:

```bash
./scripts/run-acrobot-hil.sh
```

## Control safety

- Torque must be finite and bounded before encoding.
- Inactive, stale-state, invalid-input, fault, and shutdown paths must command
  zero torque.
- Preserve the state watchdog and final zero-torque frame.
- Stop `SysIdHIL` before stopping the plant.
- SystemSimulator hot paths must remain allocation-free.

## Physical HIL boundary

Explicit approval is required immediately before physical CAN transmission,
torque/actuator startup, log replay, `sudo`, kernel module changes, interface
reconfiguration, or any operation that could energize hardware. Approval for a
virtual run does not authorize a physical run.

## Completion report

Report changed packages, checks and outcomes, skipped CAN/hardware checks, and
remaining safety or compatibility risks.
