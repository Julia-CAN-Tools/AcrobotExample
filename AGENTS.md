# AcrobotExample Agent Instructions

Keep AcrobotPlant and SysId framework-independent. AcrobotExperiment owns model adapters and experiment configuration. Preserve CAN catalogs, signal ordering, command bounds and watchdog behavior.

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
julia --project=AcrobotExperiment.jl AcrobotExperiment.jl/test/runtests.jl
```

## Physical HIL boundary

Explicit approval is required immediately before physical CAN transmission,
torque/actuator startup, log replay, `sudo`, kernel module changes, interface
reconfiguration, or any operation that could energize hardware. Approval for a
virtual run does not authorize a physical run.

## Completion report

Report changed packages, checks and outcomes, skipped CAN/hardware checks, and
remaining safety or compatibility risks.
