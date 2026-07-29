# Acrobot example workspace

The acrobot example uses the same package split as `DroneExample`.

| Layer | Plant | Excitation/controller |
| --- | --- | --- |
| Core | `AcrobotPlant.jl` | `SysId.jl` |
| Model-in-the-loop | `AcrobotMIL.jl` | `AcrobotMIL.jl` |
| Virtual HIL | `AcrobotPlantHIL.jl` | `SysIdHIL.jl` |

Run the model-in-the-loop example:

```bash
julia --project=AcrobotMIL.jl AcrobotMIL.jl/examples/run_simulation.jl
```

Check the virtual-HIL prerequisites without starting processes:

```bash
./scripts/run-acrobot-hil.sh --check
```

Start the plant, SysId process, and both Bonito dashboards:

```bash
./scripts/run-acrobot-hil.sh
```

The dashboards are available at:

- plant: <http://127.0.0.1:8050>
- SysId: <http://127.0.0.1:8060>

The launcher only frees ports owned by recognized acrobot processes. It refuses
to terminate unrelated listeners.

Runtime logs are written to `logs/`.
