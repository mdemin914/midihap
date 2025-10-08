-- midihap: random MIDI generator
-- K1 (long press): toggle play/stop
-- K2/K3: select parameter
-- K2+K3: cycle views
-- E2: adjust parameter

local MusicUtil = require "musicutil"

-- lib modules
local UI = include("lib/ui")
local PatternPlayer = include("lib/pattern_player")
local Input = include("lib/input")
local ParamSetup = include("lib/params")
local ClockHandler = include("lib/clock_handler")

-- view mode constants
local VIEW_OVERVIEW = 1
local VIEW_TRACK_MAIN = 2
local VIEW_TRACK_PATTERN = 3
local VIEW_TRACK_CC = 4
local VIEW_SYSTEM = 5
local VIEW_CLOCK = 6
local VIEW_COUNT = 6

-- helper function to create track
local function create_track(channel, muted)
  return {
    -- Track identity
    midi_channel = channel,
    muted = muted or false,

    -- Main params
    density = 50,
    prob = 80,
    oct_low = -1,
    oct_high = 2,
    length = 30,

    -- Pattern params
    pattern_mode = 1,
    chord_notes = 3,
    arp_steps = 4,
    melody_length = 8,

    -- CC params
    lfo_speed = 30,
    cc1_num = 74, cc1_amt = 0,
    cc2_num = 71, cc2_amt = 0,
    cc3_num = 73, cc3_amt = 0,
    cc4_num = 72, cc4_amt = 0,

    -- Runtime state
    active_notes = {},
    recent_notes = {},
    lfo_phase = 0,

    -- UI state
    selected_param = 1,
    selected_pattern_param = 1,
    selected_cc_param = 1
  }
end

-- state
local state = {
  -- Track system
  current_track = 1,
  selected_track = 1, -- for overview page
  num_tracks = 4,
  tracks = {
    create_track(1, false), -- track 1: unmuted
    create_track(2, true),  -- track 2: muted
    create_track(3, true),  -- track 3: muted
    create_track(4, true)   -- track 4: muted
  },

  -- Global state
  playing = true,
  view_mode = VIEW_OVERVIEW,

  -- Global param names
  param_names = { "density", "prob", "oct_low", "oct_high", "length", "midi_channel" },
  pattern_param_names = { "pattern_mode", "chord_notes", "arp_steps", "melody_length" },
  cc_param_names = { "lfo_speed", "cc1_num", "cc1_amt", "cc2_num", "cc2_amt", "cc3_num", "cc3_amt", "cc4_num", "cc4_amt" },
  system_param_names = { "midi_device", "scale_mode", "root_note" },
  clock_param_names = { "midihap_clock_source", "midihap_transport_mode" },

  selected_system_param = 1,
  selected_clock_param = 1,

  -- input management
  key_state = {
    { held = false, time = 0, long_fired = false },
    { held = false, time = 0, long_fired = false },
    { held = false, time = 0, long_fired = false }
  },

  -- Global MIDI state
  midi_device = nil,
  wave_phase = 0,

  -- clock state
  current_tempo = 120,
  clock_pulse = false,

  -- scale
  scale_names = {},
  current_scale = {}
}

-- forward declarations
function build_scale()
  local root = params:get("root_note")
  local scale_type = params:get("scale_mode")

  -- Find the widest octave range across all tracks
  local oct_low = 2
  local oct_high = -2
  for t = 1, state.num_tracks do
    local track = state.tracks[t]
    if track.oct_low < oct_low then oct_low = track.oct_low end
    if track.oct_high > oct_high then oct_high = track.oct_high end
  end

  state.current_scale = {}

  for octave = oct_low, oct_high do
    local notes = MusicUtil.generate_scale(root + (octave * 12), scale_type, 1)
    for _, note in ipairs(notes) do
      table.insert(state.current_scale, note)
    end
  end
end

function all_notes_off()
  for t = 1, state.num_tracks do
    local track = state.tracks[t]
    for note, _ in pairs(track.active_notes) do
      state.midi_device:note_off(note, 0, track.midi_channel)
    end
    track.active_notes = {}
  end
end


function cc_lfo(track_num)
  while true do
    local track = state.tracks[track_num]
    if state.playing and not track.muted then
      -- LFO speed controlled by parameter (1-100)
      local speed = track.lfo_speed / 1000 -- 0.001 to 0.1
      track.lfo_phase = track.lfo_phase + speed

      -- get LFO wave value (-1 to 1)
      local lfo_wave = math.sin(track.lfo_phase)

      -- send CC messages for each configured destination
      for i = 1, 4 do
        local cc_num = track["cc" .. i .. "_num"]
        local cc_amt = track["cc" .. i .. "_amt"]

        if cc_amt > 0 then
          -- scale LFO by amount (0-100)
          local range = (cc_amt / 100) * 63        -- max range of ±63
          local cc_value = 64 + (lfo_wave * range) -- center at 64
          cc_value = util.clamp(cc_value, 0, 127)

          state.midi_device:cc(cc_num, math.floor(cc_value), track.midi_channel)
        end
      end
    end
    clock.sleep(1 / 30)
  end
end

function note_generator(track_num)
  while true do
    -- Always fetch fresh track reference
    local track = state.tracks[track_num]

    -- Check clock source
    if params:get("midihap_clock_source") == 2 then -- MIDI clock
      -- Wait for clock pulse (non-blocking)
      if state.clock_pulse then
        -- Generate note if playing and track not muted
        if state.playing and not track.muted and #state.current_scale > 0 then
          -- check probability
          if math.random(100) <= track.prob then
            -- route to appropriate pattern mode
            local pattern_mode = track.pattern_mode

            if pattern_mode == 1 then
              PatternPlayer.play_single(track_num)
            elseif pattern_mode == 2 then
              PatternPlayer.play_chord(track_num)
            elseif pattern_mode == 3 then
              PatternPlayer.play_arp("up", track_num)
            elseif pattern_mode == 4 then
              PatternPlayer.play_arp("down", track_num)
            elseif pattern_mode == 5 then
              PatternPlayer.play_arp("random", track_num)
            elseif pattern_mode == 6 then
              PatternPlayer.play_melody(track_num)
            end
          else
            -- Add silence marker (nil note) to show time passing
            table.insert(track.recent_notes, 1, {note = nil, channel = track.midi_channel})
            if #track.recent_notes > 14 then
              table.remove(track.recent_notes)
            end
          end
        end
        -- Reset pulse flag after this track processes it
        if track_num == state.num_tracks then
          state.clock_pulse = false
        end
      end
      clock.sleep(1/100) -- poll at 100Hz
    else
      -- Use internal timing based on density (refresh track each iteration)
      local wait_time = 60 / track.density
      clock.sleep(wait_time)

      -- Refresh track reference after sleep
      track = state.tracks[track_num]

      -- Generate note if playing and track not muted
      if state.playing and not track.muted and #state.current_scale > 0 then
        -- check probability
        if math.random(100) <= track.prob then
          -- route to appropriate pattern mode
          local pattern_mode = track.pattern_mode

          if pattern_mode == 1 then
            PatternPlayer.play_single(track_num)
          elseif pattern_mode == 2 then
            PatternPlayer.play_chord(track_num)
          elseif pattern_mode == 3 then
            PatternPlayer.play_arp("up", track_num)
          elseif pattern_mode == 4 then
            PatternPlayer.play_arp("down", track_num)
          elseif pattern_mode == 5 then
            PatternPlayer.play_arp("random", track_num)
          elseif pattern_mode == 6 then
            PatternPlayer.play_melody(track_num)
          end
        else
          -- Add silence marker (nil note) to show time passing
          table.insert(track.recent_notes, 1, {note = nil, channel = track.midi_channel})
          if #track.recent_notes > 14 then
            table.remove(track.recent_notes)
          end
        end
      end
    end
  end
end

function screen_refresh()
  while true do
    -- update wave animation
    if state.playing then
      state.wave_phase = state.wave_phase + 0.3
    end
    redraw()
    clock.sleep(1 / 15)
  end
end

function setup_clock_handler()
  -- Called when clock MIDI device changes
  ClockHandler.setup()
end

function init()
  -- build scale list
  for i = 1, #MusicUtil.SCALES do
    table.insert(state.scale_names, string.lower(MusicUtil.SCALES[i].name))
  end

  -- initialize lib modules
  UI.init(state)
  PatternPlayer.init(state)
  Input.init(state, all_notes_off)
  ClockHandler.init(state, all_notes_off)
  ParamSetup.init(state.scale_names, build_scale, all_notes_off, state)

  -- make clock handler setup accessible to params
  state.setup_clock_handler = setup_clock_handler

  -- setup parameters
  ParamSetup.setup()

  -- connect MIDI device
  state.midi_device = midi.connect(1)

  -- setup clock handler to use same MIDI device
  setup_clock_handler()

  -- start processes
  build_scale()

  -- start generators for each track
  for t = 1, state.num_tracks do
    clock.run(note_generator, t)
    clock.run(cc_lfo, t)
  end

  clock.run(screen_refresh)
  clock.run(Input.check_long_press)
end

function key(n, z)
  Input.key(n, z)
end

function enc(n, d)
  Input.enc(n, d)
end

function redraw()
  UI.redraw()
end
