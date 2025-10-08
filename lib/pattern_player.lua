-- pattern_player.lua - pattern generation functions for midihap

local PatternPlayer = {}

-- module will receive state references from main
local state = {}

function PatternPlayer.init(state_ref)
  state = state_ref
end

function PatternPlayer.play_single(track_num)
  local track = state.tracks[track_num]

  -- pick random note from scale
  local note = state.current_scale[math.random(#state.current_scale)]

  -- send note on
  state.midi_device:note_on(note, 100, track.midi_channel)
  track.active_notes[note] = true

  -- schedule note off
  local length = track.length / 10  -- convert to seconds

  -- add to recent notes (keep last 14)
  table.insert(track.recent_notes, 1, {note = note, channel = track.midi_channel, length = length})
  if #track.recent_notes > 14 then
    table.remove(track.recent_notes)
  end
  clock.run(function()
    clock.sleep(length)
    state.midi_device:note_off(note, 0, track.midi_channel)
    track.active_notes[note] = nil
  end)
end

function PatternPlayer.play_chord(track_num)
  local track = state.tracks[track_num]
  local num_notes = track.chord_notes
  local notes = {}

  -- pick random unique notes from scale
  for i = 1, num_notes do
    local note = state.current_scale[math.random(#state.current_scale)]
    table.insert(notes, note)
  end

  -- schedule note offs
  local length = track.length / 10

  -- play all notes
  for _, note in ipairs(notes) do
    state.midi_device:note_on(note, 100, track.midi_channel)
    track.active_notes[note] = true

    -- add to recent notes
    table.insert(track.recent_notes, 1, {note = note, channel = track.midi_channel, length = length})
    if #track.recent_notes > 14 then
      table.remove(track.recent_notes)
    end
  end
  clock.run(function()
    clock.sleep(length)
    for _, note in ipairs(notes) do
      state.midi_device:note_off(note, 0, track.midi_channel)
      track.active_notes[note] = nil
    end
  end)
end

function PatternPlayer.play_arp(direction, track_num)
  local track = state.tracks[track_num]
  local num_steps = track.arp_steps
  local arp_notes = {}

  if direction == "random" then
    -- pick completely random notes from scale
    for i = 1, num_steps do
      local note = state.current_scale[math.random(#state.current_scale)]
      table.insert(arp_notes, note)
    end
  else
    -- sequential arp (up or down)
    local base_note = state.current_scale[math.random(#state.current_scale)]

    -- build arp from scale starting at base note
    local base_index = 1
    for i, note in ipairs(state.current_scale) do
      if note == base_note then
        base_index = i
        break
      end
    end

    -- collect arp notes
    for i = 0, num_steps - 1 do
      local idx = base_index + i
      if idx <= #state.current_scale then
        table.insert(arp_notes, state.current_scale[idx])
      end
    end

    -- reverse if descending
    if direction == "down" then
      local reversed = {}
      for i = #arp_notes, 1, -1 do
        table.insert(reversed, arp_notes[i])
      end
      arp_notes = reversed
    end
  end

  -- play arpeggio
  clock.run(function()
    local note_length = track.length / 10
    local step_time = note_length / num_steps

    for _, note in ipairs(arp_notes) do
      state.midi_device:note_on(note, 100, track.midi_channel)
      track.active_notes[note] = true

      -- add to recent notes
      table.insert(track.recent_notes, 1, {note = note, channel = track.midi_channel, length = step_time})
      if #track.recent_notes > 4 then
        table.remove(track.recent_notes)
      end

      clock.sleep(step_time)

      state.midi_device:note_off(note, 0, track.midi_channel)
      track.active_notes[note] = nil
    end
  end)
end

function PatternPlayer.play_melody(track_num)
  -- placeholder for melody mode
  PatternPlayer.play_single(track_num)
end

return PatternPlayer
