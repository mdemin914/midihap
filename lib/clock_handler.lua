-- clock_handler.lua - MIDI clock and transport handling for midihap

local ClockHandler = {}

-- module state
local state = {}
local all_notes_off_callback = nil

-- MIDI clock constants
local CLOCK_MSG = 0xF8
local START_MSG = 0xFA
local CONTINUE_MSG = 0xFB
local STOP_MSG = 0xFC

-- clock tracking
local clock_count = 0
local ppqn = 24 -- MIDI clock pulses per quarter note
local tempo_history = {}
local tempo_history_size = 8
local last_clock_time = 0

function ClockHandler.init(state_ref, all_notes_off_fn)
  state = state_ref
  all_notes_off_callback = all_notes_off_fn

  -- initialize tempo history
  for i = 1, tempo_history_size do
    tempo_history[i] = 120 -- default tempo
  end
end

function ClockHandler.calculate_tempo()
  -- Calculate tempo from time between clock messages
  local current_time = util.time()

  if last_clock_time > 0 then
    local time_diff = current_time - last_clock_time
    if time_diff > 0 then
      -- Calculate BPM: 60 / (time_between_clocks * 24)
      local bpm = 60 / (time_diff * ppqn)

      -- Clamp to reasonable range
      bpm = util.clamp(bpm, 20, 999)

      -- Add to history and calculate average
      table.remove(tempo_history, 1)
      table.insert(tempo_history, bpm)

      local sum = 0
      for i = 1, tempo_history_size do
        sum = sum + tempo_history[i]
      end
      state.current_tempo = sum / tempo_history_size
    end
  end

  last_clock_time = current_time
end

function ClockHandler.handle_midi_event(data)
  local msg = midi.to_msg(data)

  -- Handle clock messages
  if msg.type == "clock" then
    -- Auto-detect and switch to MIDI clock if not already set
    if params:get("midihap_clock_source") == 1 then -- currently internal
      params:set("midihap_clock_source", 2) -- switch to MIDI
      print("auto-detected MIDI clock, switching to MIDI sync")
    end

    if params:get("midihap_clock_source") == 2 then -- MIDI clock
      ClockHandler.calculate_tempo()
      clock_count = clock_count + 1

      -- Trigger on quarter notes (every 24 clocks)
      if clock_count % ppqn == 0 then
        state.clock_pulse = true
      end
    end

  -- Handle transport messages
  elseif msg.type == "start" then
    local transport_mode = params:get("midihap_transport_mode")
    if transport_mode >= 2 then -- start/stop or start/stop/continue
      state.playing = true
      clock_count = 0
      state.clock_pulse = true
    end

  elseif msg.type == "continue" then
    local transport_mode = params:get("midihap_transport_mode")
    if transport_mode == 3 then -- start/stop/continue
      state.playing = true
      state.clock_pulse = true
    end

  elseif msg.type == "stop" then
    local transport_mode = params:get("midihap_transport_mode")
    if transport_mode >= 2 then -- start/stop or start/stop/continue
      state.playing = false
      if all_notes_off_callback then
        all_notes_off_callback()
      end
    end
  end
end

function ClockHandler.setup()
  -- Set up MIDI event handler on the main MIDI device for clock messages
  if state.midi_device then
    state.midi_device.event = function(data)
      ClockHandler.handle_midi_event(data)
    end
  end
end

function ClockHandler.get_wait_time()
  -- Return wait time based on clock source
  if params:get("midihap_clock_source") == 2 then -- MIDI clock
    -- Wait for next clock pulse
    return nil -- signal to use pulse-based timing
  else
    -- Use internal density parameter
    local density = params:get("density")
    return 60 / density
  end
end

return ClockHandler
