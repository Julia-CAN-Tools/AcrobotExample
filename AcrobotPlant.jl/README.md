# AcrobotPlant

Framework-independent acrobot equations and a fixed-step SciML RK4 integrator.

```julia
using AcrobotPlant

integrator = init_integrator(
    state=AcrobotState(theta1=1.0, theta2=0.5),
    dt=0.001,
)
set_torque!(integrator, 1.0, 0.0)
step!(integrator)
```
