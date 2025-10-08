# midihap

Random MIDI generator for norns - happy accidents through probability and chaos.

## Features

- Random note generation from any musical scale
- Adjustable probability, density, and note length
- Configurable octave range
- Real-time parameter control
- MIDI output to any device/channel

## Controls

### Keys

- **K1 (long press)**: Toggle play/stop
- **K2**: Previous parameter
- **K3**: Next parameter
- **K2 + K3**: Cycle through views (main, system, pattern, CC modulation, clock)

### Encoders

- **E2**: Adjust selected parameter value

## Parameters

### Main Parameters (E2)

- **density** (1-100): Notes per minute - controls how frequently notes trigger
- **prob** (0-100%): Probability that a note will play when triggered
- **oct_low** (-2 to +2): Lowest octave in range (relative to root)
- **oct_high** (-2 to +2): Highest octave in range (relative to root)
- **length** (1-100): Note length in tenths of a second (0.1s - 10s)

### System Parameters (cycle views with K2+K3)

- **MIDI device**: Select output MIDI device
- **MIDI channel**: Output MIDI channel (1-16)
- **scale**: Choose from all available musical scales (default: minor pentatonic)
- **root note**: Set the root note (displays as note names like C4, F#3, etc.)

### Clock Parameters (clock view - cycle with K2+K3)

- **clock source**: Internal or MIDI clock sync
- **transport mode**:
  - ignore: transport messages are ignored
  - start/stop: respond to MIDI start/stop messages
  - start/stop/continue: respond to MIDI start/stop/continue messages

Clock messages are received from the main MIDI device (set in system view). The clock view displays the current detected tempo when synced to MIDI clock.

## Tips

- Start with **prob** at 80% and **density** at 50 for moderate randomness
- Lower **prob** to 30-50% for sparse, ambient patterns
- Set **oct_low** = **oct_high** = 0 for single-octave melodies
- Use wide octave ranges (-2 to +2) for more chaotic results
- Combine with external synths, DAWs, or other norns scripts via MIDI
- Try different scales - major pentatonic for happy accidents, chromatic for chaos

## MIDI Setup

Make sure to:

1. Connect your MIDI device to norns
2. Set the correct MIDI channel in system params view (K2+K3 to cycle views)
3. Long press K1 to start generating

All active notes are turned off when you stop playback or change MIDI channel.

### Clock Sync Setup

To sync midihap to an external MIDI clock:

1. Make sure your MIDI clock source is connected to the **MIDI device** set in the system view (press K2+K3 to cycle to system view)
2. Press **K2+K3** to cycle to the **clock view** (5th view)
3. Use **K2/K3** to select parameters and **E2** to adjust:
   - Set **clock source** to "MIDI"
   - Choose your **transport mode**:
     - **ignore**: Manual start/stop only (K1 long press)
     - **start/stop**: Responds to MIDI start/stop messages
     - **start/stop/continue**: Also responds to MIDI continue messages

When synced to MIDI clock:
- **density** parameter is ignored (tempo comes from external clock)
- Notes trigger on quarter note beats (24 PPQN)
- Transport messages control playback (if enabled)
- Current tempo is displayed at the bottom of the clock view

---

_midihap v1.1_
