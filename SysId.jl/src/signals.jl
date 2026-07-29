"""
Excitation signal generators for system identification.

Four signal types with `evaluate(signal, t) -> Float64`:
- SineSignal, ChirpSignal, StepSignal, PulseSignal
"""

abstract type AbstractSignal end

# ── Sine ──────────────────────────────────────────────────────────────────────

struct SineSignal <: AbstractSignal
    amplitude::Float64
    frequency::Float64
    phase::Float64
    offset::Float64
end

SineSignal(; amplitude=1.0, frequency=1.0, phase=0.0, offset=0.0) =
    SineSignal(amplitude, frequency, phase, offset)

evaluate(s::SineSignal, t::Float64) =
    s.amplitude * sin(2π * s.frequency * t + s.phase) + s.offset

# ── Chirp ─────────────────────────────────────────────────────────────────────

struct ChirpSignal <: AbstractSignal
    amplitude::Float64
    f_start::Float64
    f_end::Float64
    duration::Float64
    offset::Float64
end

ChirpSignal(; amplitude=1.0, f_start=0.1, f_end=5.0, duration=10.0, offset=0.0) =
    ChirpSignal(amplitude, f_start, f_end, duration, offset)

function evaluate(s::ChirpSignal, t::Float64)
    k = (s.f_end - s.f_start) / s.duration
    return s.amplitude * sin(2π * (s.f_start * t + 0.5 * k * t^2)) + s.offset
end

# ── Step ──────────────────────────────────────────────────────────────────────

struct StepSignal <: AbstractSignal
    amplitude::Float64
    step_time::Float64
    offset::Float64
end

StepSignal(; amplitude=1.0, step_time=0.0, offset=0.0) =
    StepSignal(amplitude, step_time, offset)

evaluate(s::StepSignal, t::Float64) =
    t >= s.step_time ? s.amplitude + s.offset : s.offset

# ── Pulse ─────────────────────────────────────────────────────────────────────

struct PulseSignal <: AbstractSignal
    amplitude::Float64
    pulse_start::Float64
    pulse_width::Float64
    offset::Float64
end

PulseSignal(; amplitude=1.0, pulse_start=0.0, pulse_width=1.0, offset=0.0) =
    PulseSignal(amplitude, pulse_start, pulse_width, offset)

function evaluate(s::PulseSignal, t::Float64)
    if t >= s.pulse_start && t < s.pulse_start + s.pulse_width
        return s.amplitude + s.offset
    end
    return s.offset
end
