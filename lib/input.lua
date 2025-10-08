-- input.lua - key and encoder handling for midihap

local Input = {}

-- view mode constants
local VIEW_OVERVIEW = 1
local VIEW_TRACK_MAIN = 2
local VIEW_TRACK_PATTERN = 3
local VIEW_TRACK_CC = 4
local VIEW_SYSTEM = 5
local VIEW_CLOCK = 6
local VIEW_COUNT = 6

-- module will receive state references from main
local state = {}
local all_notes_off_callback = nil

local LONG_PRESS_TIME = 0.5 -- seconds for long press

function Input.init(state_ref, all_notes_off_fn)
  state = state_ref
  all_notes_off_callback = all_notes_off_fn
end

function Input.check_long_press()
  while true do
    clock.sleep(0.1)
    for i = 1, 3 do
      if state.key_state[i].held and not state.key_state[i].long_fired then
        if util.time() - state.key_state[i].time >= LONG_PRESS_TIME then
          state.key_state[i].long_fired = true
          Input.handle_long_press(i)
        end
      end
    end
  end
end

function Input.handle_long_press(n)
  -- handle long press actions here
  if n == 1 then
    if state.view_mode == VIEW_OVERVIEW then
      -- K1 on overview: mute/unmute selected track
      local track = state.tracks[state.selected_track]
      track.muted = not track.muted
      if track.muted then
        -- turn off all notes for this track
        for note, _ in pairs(track.active_notes) do
          state.midi_device:note_off(note, 0, track.midi_channel)
        end
        track.active_notes = {}
      end
    else
      -- K1 long press on other pages - global play/stop
      state.playing = not state.playing
      if not state.playing then
        all_notes_off_callback()
      end
    end
  end
end

function Input.key(n, z)
  -- track key press/release timing
  if z == 1 then
    state.key_state[n].held = true
    state.key_state[n].time = util.time()
    state.key_state[n].long_fired = false
  else
    state.key_state[n].held = false
  end

  -- KEY RELEASE (z == 0)
  if z == 0 then
    local press_duration = util.time() - state.key_state[n].time
    local is_short = press_duration < LONG_PRESS_TIME

    if n == 2 and is_short and not state.key_state[3].held and not state.key_state[n].long_fired then
      -- K2 short press (no combo): previous parameter/track
      if state.view_mode == VIEW_OVERVIEW then
        state.selected_track = state.selected_track - 1
        if state.selected_track < 1 then
          state.selected_track = state.num_tracks
        end
      elseif state.view_mode == VIEW_TRACK_MAIN then
        local track = state.tracks[state.current_track]
        track.selected_param = track.selected_param - 1
        if track.selected_param < 1 then
          track.selected_param = 6
        end
      elseif state.view_mode == VIEW_TRACK_PATTERN then
        local track = state.tracks[state.current_track]
        track.selected_pattern_param = track.selected_pattern_param - 1
        if track.selected_pattern_param < 1 then
          track.selected_pattern_param = 4
        end
      elseif state.view_mode == VIEW_TRACK_CC then
        local track = state.tracks[state.current_track]
        track.selected_cc_param = track.selected_cc_param - 1
        if track.selected_cc_param < 1 then
          track.selected_cc_param = 9
        end
      elseif state.view_mode == VIEW_SYSTEM then
        state.selected_system_param = state.selected_system_param - 1
        if state.selected_system_param < 1 then
          state.selected_system_param = 3
        end
      elseif state.view_mode == VIEW_CLOCK then
        state.selected_clock_param = state.selected_clock_param - 1
        if state.selected_clock_param < 1 then
          state.selected_clock_param = 2
        end
      end
    elseif n == 3 and is_short and not state.key_state[2].held and not state.key_state[n].long_fired then
      -- K3 short press (no combo): next parameter/track
      if state.view_mode == VIEW_OVERVIEW then
        state.selected_track = state.selected_track + 1
        if state.selected_track > state.num_tracks then
          state.selected_track = 1
        end
      elseif state.view_mode == VIEW_TRACK_MAIN then
        local track = state.tracks[state.current_track]
        track.selected_param = track.selected_param + 1
        if track.selected_param > 6 then
          track.selected_param = 1
        end
      elseif state.view_mode == VIEW_TRACK_PATTERN then
        local track = state.tracks[state.current_track]
        track.selected_pattern_param = track.selected_pattern_param + 1
        if track.selected_pattern_param > 4 then
          track.selected_pattern_param = 1
        end
      elseif state.view_mode == VIEW_TRACK_CC then
        local track = state.tracks[state.current_track]
        track.selected_cc_param = track.selected_cc_param + 1
        if track.selected_cc_param > 9 then
          track.selected_cc_param = 1
        end
      elseif state.view_mode == VIEW_SYSTEM then
        state.selected_system_param = state.selected_system_param + 1
        if state.selected_system_param > 3 then
          state.selected_system_param = 1
        end
      elseif state.view_mode == VIEW_CLOCK then
        state.selected_clock_param = state.selected_clock_param + 1
        if state.selected_clock_param > 2 then
          state.selected_clock_param = 1
        end
      end
    end
  end
end

function Input.enc(n, d)
  if n == 2 then
    -- E2: adjust parameter or cycle pages (K2+E2)
    if state.key_state[2].held then
      -- K2 held + E2: cycle pages
      state.view_mode = state.view_mode + d
      if state.view_mode > VIEW_COUNT then
        state.view_mode = 1
      elseif state.view_mode < 1 then
        state.view_mode = VIEW_COUNT
      end
    else
      -- E2 alone: adjust parameter based on view mode
      if state.view_mode == VIEW_OVERVIEW then
        -- On overview, adjust selected track's probability
        local track = state.tracks[state.selected_track]
        track.prob = util.clamp(track.prob + d, 0, 100)
      elseif state.view_mode == VIEW_TRACK_MAIN then
        local track = state.tracks[state.current_track]
        local param_id = state.param_names[track.selected_param]
        if param_id == "midi_channel" then
          track.midi_channel = util.clamp(track.midi_channel + d, 1, 16)
        elseif param_id == "density" then
          track.density = util.clamp(track.density + d, 1, 100)
        elseif param_id == "prob" then
          track.prob = util.clamp(track.prob + d, 0, 100)
        elseif param_id == "oct_low" then
          track.oct_low = util.clamp(track.oct_low + d, -2, 2)
        elseif param_id == "oct_high" then
          track.oct_high = util.clamp(track.oct_high + d, -2, 2)
        elseif param_id == "length" then
          track.length = util.clamp(track.length + d, 1, 100)
        end
      elseif state.view_mode == VIEW_TRACK_PATTERN then
        local track = state.tracks[state.current_track]
        local param_id = state.pattern_param_names[track.selected_pattern_param]
        if param_id == "pattern_mode" then
          track.pattern_mode = util.clamp(track.pattern_mode + d, 1, 6)
        elseif param_id == "chord_notes" then
          track.chord_notes = util.clamp(track.chord_notes + d, 2, 4)
        elseif param_id == "arp_steps" then
          track.arp_steps = util.clamp(track.arp_steps + d, 2, 8)
        elseif param_id == "melody_length" then
          track.melody_length = util.clamp(track.melody_length + d, 4, 16)
        end
      elseif state.view_mode == VIEW_TRACK_CC then
        local track = state.tracks[state.current_track]
        local param_id = state.cc_param_names[track.selected_cc_param]
        if param_id == "lfo_speed" then
          track.lfo_speed = util.clamp(track.lfo_speed + d, 1, 100)
        elseif param_id:match("cc%d_num") then
          local cc_num = param_id:match("cc(%d)_num")
          track["cc" .. cc_num .. "_num"] = util.clamp(track["cc" .. cc_num .. "_num"] + d, 0, 127)
        elseif param_id:match("cc%d_amt") then
          local cc_num = param_id:match("cc(%d)_amt")
          track["cc" .. cc_num .. "_amt"] = util.clamp(track["cc" .. cc_num .. "_amt"] + d, 0, 100)
        end
      elseif state.view_mode == VIEW_SYSTEM then
        local param_id = state.system_param_names[state.selected_system_param]
        params:delta(param_id, d)
      elseif state.view_mode == VIEW_CLOCK then
        local param_id = state.clock_param_names[state.selected_clock_param]
        params:delta(param_id, d)
      end
    end
  elseif n == 3 then
    -- E3: pattern mode on overview, or switch tracks (K3+E3) on track pages
    if state.view_mode == VIEW_OVERVIEW then
      -- E3 on overview page: adjust pattern mode for selected track
      local track = state.tracks[state.selected_track]
      track.pattern_mode = util.clamp(track.pattern_mode + d, 1, 6)
    elseif state.key_state[3].held and (state.view_mode >= VIEW_TRACK_MAIN and state.view_mode <= VIEW_TRACK_CC) then
      -- K3 held + E3 on track pages: switch tracks
      state.current_track = state.current_track + d
      if state.current_track > state.num_tracks then
        state.current_track = 1
      elseif state.current_track < 1 then
        state.current_track = state.num_tracks
      end
      print("switched to track " .. state.current_track)
    end
  end
end

return Input
