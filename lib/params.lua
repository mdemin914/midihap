-- params.lua - parameter setup for midihap

local Params = {}
local MusicUtil = require "musicutil"

-- module will receive references from main
local scale_names = {}
local build_scale_callback = nil
local all_notes_off_callback = nil
local state_ref = nil

function Params.init(scale_names_ref, build_scale_fn, all_notes_off_fn, state)
  scale_names = scale_names_ref
  build_scale_callback = build_scale_fn
  all_notes_off_callback = all_notes_off_fn
  state_ref = state
end

function Params.setup()
  -- Scale parameters
  params:add {
    type = "option",
    id = "scale_mode",
    name = "scale",
    options = scale_names,
    default = 5, -- minor pentatonic
    action = function(value)
      build_scale_callback()
    end
  }

  params:add {
    type = "number",
    id = "root_note",
    name = "root note",
    min = 0,
    max = 127,
    default = 60,
    formatter = function(param)
      return MusicUtil.note_num_to_name(param:get(), true)
    end,
    action = function(value)
      build_scale_callback()
    end
  }

  -- MIDI setup
  local midi_device_list = {}
  for i = 1, #midi.vports do
    local long_name = midi.vports[i].name
    local short_name = string.len(long_name) > 15 and util.acronym(long_name) or long_name
    table.insert(midi_device_list, i .. ": " .. short_name)
  end

  params:add {
    type = "option",
    id = "midi_device",
    name = "MIDI device",
    options = midi_device_list,
    default = 1,
    action = function(value)
      all_notes_off_callback()
      state_ref.midi_device = midi.connect(value)
      -- Re-setup clock handler with new MIDI device
      if state_ref.setup_clock_handler then
        state_ref.setup_clock_handler()
      end
    end
  }

  -- Clock sync parameters
  params:add {
    type = "option",
    id = "midihap_clock_source",
    name = "clock source",
    options = { "internal", "MIDI" },
    default = 1,
    action = function(value)
      -- Reset clock state when switching
      state_ref.clock_pulse = false
      if value == 2 then
        -- Switching to MIDI clock - setup handler
        if state_ref.setup_clock_handler then
          state_ref.setup_clock_handler()
        end
      end
    end
  }

  params:add {
    type = "option",
    id = "midihap_transport_mode",
    name = "transport mode",
    options = { "ignore", "start/stop", "start/stop/continue" },
    default = 2
  }
end

return Params
