# SysId

Small, framework-independent excitation signal library.

```julia
using SysId

excitation = Excitation(
    tau1_signal=ChirpSignal(amplitude=2.0, duration=30.0),
    tau2_signal=SineSignal(amplitude=1.0, frequency=0.5),
)
command = step!(excitation, 0.01)
```
