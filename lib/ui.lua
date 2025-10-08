-- ui.lua - drawing and display functions for midihap

local UI = {}
local MusicUtil = require "musicutil"

-- view mode constants
local VIEW_OVERVIEW = 1
local VIEW_TRACK_MAIN = 2
local VIEW_TRACK_PATTERN = 3
local VIEW_TRACK_CC = 4
local VIEW_SYSTEM = 5
local VIEW_CLOCK = 6

-- module will receive state references from main
local state = {}

function UI.init(state_ref)
  state = state_ref
end

function UI.redraw()
  -- Don't draw custom UI if params menu is active
  if _menu.mode then
    return
  end

  screen.clear()

  if state.view_mode == VIEW_OVERVIEW then
    UI.draw_overview()
  elseif state.view_mode == VIEW_TRACK_MAIN then
    UI.draw_track_main()
  elseif state.view_mode == VIEW_TRACK_PATTERN then
    UI.draw_track_pattern()
  elseif state.view_mode == VIEW_TRACK_CC then
    UI.draw_track_cc()
  elseif state.view_mode == VIEW_SYSTEM then
    UI.draw_system_view()
  elseif state.view_mode == VIEW_CLOCK then
    UI.draw_clock_view()
  end

  screen.update()
end

function UI.draw_overview()
  -- Header
  screen.level(15)
  screen.move(5, 10)
  screen.text("TRACKS")

  -- Tempo display
  screen.level(8)
  screen.move(50, 10)
  screen.text(string.format("%.0f BPM", state.current_tempo))

  screen.level(4)
  screen.move(120, 10)
  screen.text_right("1/6")

  -- Pattern mode names
  local pattern_names = { "single", "chord", "arp up", "arp down", "arp rand", "melody" }

  -- Table header
  screen.level(6)
  screen.move(12, 20)
  screen.text("#")
  screen.move(22, 20)
  screen.text("PATTERN")
  screen.move(56, 20)
  screen.text("CH")
  screen.move(72, 20)
  screen.text("PROB")
  screen.move(97, 20)
  screen.text("NOTES")

  -- Draw 4 tracks
  for t = 1, state.num_tracks do
    local track = state.tracks[t]
    local y = 19 + (t * 9)
    local selected = (t == state.selected_track)

    -- Playing/muted/stopped indicator
    screen.level(selected and 15 or 8)
    screen.move(5, y)
    if track.muted then
      screen.text("║")
    elseif state.playing then
      screen.text("▶")
    else
      screen.text("□")
    end

    -- Track number
    screen.level(selected and 15 or 8)
    screen.move(12, y)
    screen.text(t)

    -- Pattern mode
    screen.level(selected and 15 or 8)
    screen.move(22, y)
    screen.text(pattern_names[track.pattern_mode])

    -- MIDI channel
    screen.level(selected and 15 or 8)
    screen.move(56, y)
    screen.text(string.format("%02d", track.midi_channel))

    -- Probability (numeric)
    screen.level(selected and 15 or 8)
    screen.move(72, y)
    screen.text(string.format("%02d", track.prob))

    -- Note visualizer (shows recent notes as horizontal bars with length)
    local viz_x_start = 97
    local viz_width = 28
    local viz_height = 6
    local pixels_per_second = 8 -- scale factor for visualizing note length

    -- Draw recent notes as horizontal bars at relative pitch heights
    for i = 1, math.min(14, #track.recent_notes) do
      local note_data = track.recent_notes[i]
      if note_data and note_data.note then
        -- Map MIDI note to visual height (0-127 -> 0-viz_height)
        local note_y = y - math.floor((note_data.note % 24) / 24 * viz_height)
        local note_x = viz_x_start + (i - 1) * 2

        -- Calculate bar length based on note length
        local bar_length = 1 -- minimum 1 pixel
        if note_data.length then
          bar_length = math.max(1, math.floor(note_data.length * pixels_per_second))
          bar_length = math.min(bar_length, 4) -- cap at 4 pixels to avoid overlap
        end

        -- Fade older notes
        local brightness = math.max(1, 12 - i)
        screen.level(selected and brightness or math.floor(brightness / 2))

        -- Draw horizontal bar for note length
        screen.move(note_x, note_y)
        screen.line(note_x + bar_length - 1, note_y)
        screen.stroke()
      end
    end
  end

  -- Footer help text
  screen.level(4)
  screen.move(5, 62)
  screen.text("K2/K3:Sel E2:Prob E3:Mode")
end

function UI.draw_track_main()
  local track = state.tracks[state.current_track]

  -- Header
  screen.level(15)
  screen.move(5, 10)
  screen.text("TRK " .. state.current_track .. " MAIN")

  screen.level(4)
  screen.move(120, 10)
  screen.text_right("2/6")

  -- draw parameters
  for i = 1, 6 do
    local param_id = state.param_names[i]
    local value

    if param_id == "midi_channel" then
      value = track.midi_channel
    else
      value = track[param_id]
    end

    local y = 20 + (i * 7)

    -- highlight selected
    if i == track.selected_param then
      screen.level(15)
    else
      screen.level(4)
    end

    screen.move(5, y)
    screen.text(param_id .. ":" .. value)
  end
end

function UI.draw_system_view()
  -- FULL WIDTH: system parameters
  screen.level(15)
  screen.move(5, 10)
  screen.text("SYSTEM PARAMS")

  screen.level(4)
  screen.move(120, 10)
  screen.text_right("5/6")

  -- draw system parameters
  for i = 1, 3 do
    local param_id = state.system_param_names[i]
    local value

    if param_id == "midi_device" then
      local dev_num = params:get(param_id)
      value = dev_num
    elseif param_id == "scale_mode" then
      value = state.scale_names[params:get(param_id)]
    elseif param_id == "root_note" then
      value = MusicUtil.note_num_to_name(params:get(param_id), true)
    else
      value = params:get(param_id)
    end

    local y = 20 + (i * 10)

    -- highlight selected
    if i == state.selected_system_param then
      screen.level(15)
    else
      screen.level(4)
    end

    screen.move(10, y)
    local display_name = param_id:gsub("_", " ")
    screen.text(display_name .. ": " .. value)
  end
end

function UI.draw_track_pattern()
  local track = state.tracks[state.current_track]

  -- Header
  screen.level(15)
  screen.move(5, 10)
  screen.text("TRK " .. state.current_track .. " PATTERN")

  screen.level(4)
  screen.move(120, 10)
  screen.text_right("3/6")

  -- draw pattern parameters
  for i = 1, 4 do
    local param_id = state.pattern_param_names[i]
    local value

    if param_id == "pattern_mode" then
      local mode_options = {"single", "chord", "arp up", "arp down", "arp rand", "melody"}
      value = mode_options[track.pattern_mode]
    else
      value = track[param_id]
    end

    local y = 20 + (i * 10)

    -- highlight selected
    if i == track.selected_pattern_param then
      screen.level(15)
    else
      screen.level(4)
    end

    screen.move(10, y)
    local display_name = param_id:gsub("_", " ")
    screen.text(display_name .. ": " .. value)
  end
end

function UI.draw_track_cc()
  local track = state.tracks[state.current_track]

  -- Header
  screen.level(15)
  screen.move(5, 10)
  screen.text("TRK " .. state.current_track .. " CC")

  screen.level(4)
  screen.move(120, 10)
  screen.text_right("4/6")

  -- LFO speed at top
  local lfo_speed = track.lfo_speed
  local y = 20

  if track.selected_cc_param == 1 then
    screen.level(15)
  else
    screen.level(4)
  end
  screen.move(10, y)
  screen.text("LFO speed: " .. lfo_speed)

  -- draw 4 CC destinations (combined on one line)
  for i = 1, 4 do
    local cc_num = track["cc" .. i .. "_num"]
    local cc_amt = track["cc" .. i .. "_amt"]

    -- calculate param indices: 1=lfo, 2=cc1_num, 3=cc1_amt, 4=cc2_num, etc
    local num_param_idx = 1 + (i * 2) - 1  -- simplified: i*2
    local amt_param_idx = 1 + (i * 2)      -- simplified: i*2 + 1

    y = 28 + (i * 9)
    screen.move(10, y)

    -- CC row number - bold if this row is selected
    if track.selected_cc_param == num_param_idx or track.selected_cc_param == amt_param_idx then
      screen.level(15)
    else
      screen.level(4)
    end
    screen.text("CC" .. i .. " ")

    -- CC number - bold only if selected
    if track.selected_cc_param == num_param_idx then
      screen.level(15)
    else
      screen.level(4)
    end
    screen.text("#" .. cc_num .. " ")

    -- CC amount - bold only if selected
    if track.selected_cc_param == amt_param_idx then
      screen.level(15)
    else
      screen.level(4)
    end
    screen.text("amt:" .. cc_amt)
  end
end

function UI.draw_clock_view()
  -- FULL WIDTH: clock and sync parameters
  screen.level(15)
  screen.move(5, 10)
  screen.text("CLOCK & SYNC")

  screen.level(4)
  screen.move(120, 10)
  screen.text_right("6/6")

  -- draw clock parameters
  for i = 1, 2 do
    local param_id = state.clock_param_names[i]
    local value

    if param_id == "midihap_clock_source" then
      local options = {"internal", "MIDI"}
      value = options[params:get(param_id)]
    elseif param_id == "midihap_transport_mode" then
      local options = {"ignore", "start/stop", "start/stop/continue"}
      value = options[params:get(param_id)]
    else
      value = params:get(param_id)
    end

    local y = 20 + (i * 10)

    -- highlight selected
    if i == state.selected_clock_param then
      screen.level(15)
    else
      screen.level(4)
    end

    screen.move(10, y)
    local display_name = param_id:gsub("_", " ")
    screen.text(display_name .. ": " .. value)
  end

  -- Show MIDI device info
  screen.level(6)
  screen.move(10, 45)
  screen.text("clock device: main MIDI")

  -- Show current tempo if MIDI synced
  if params:get("midihap_clock_source") == 2 then
    screen.level(8)
    screen.move(10, 55)
    local tempo = state.current_tempo or 120
    screen.text("tempo: " .. string.format("%.1f", tempo) .. " BPM")
  end
end

return UI
