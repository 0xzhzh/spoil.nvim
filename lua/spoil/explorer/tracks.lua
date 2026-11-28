local api = require("spoil.api")
local config = require("spoil.config")
local format = require("spoil.format")
local paging = require("spoil.paging")

local function track_of(item)
  return item.item or item.track
end

local function artists_of(track)
  local names = {}
  for _, artist in ipairs(track.artists or {}) do
    if artist.name then names[#names + 1] = artist.name end
  end
  return #names > 0 and table.concat(names, ", ") or "?"
end

local function duration_of(track)
  if type(track.duration_ms) ~= "number" then return "?" end
  local seconds = math.floor(track.duration_ms / 1000)
  return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function selected_track(ctx)
  if not ctx or not ctx.selected_item then return nil end
  local item = ctx.selected_item()
  if item and item.__spoil_show_more then
    if ctx.show_more then ctx.show_more() end
    return nil
  end
  return track_of(item or {})
end

local function fetch_page(ctx, offset, limit, cb)
  api.playlist_items({ playlist_id = ctx.playlist_id, limit = limit, offset = offset }, function(err, data)
    if err then return cb(err) end
    cb(nil, data and data.items or {}, data and data.next ~= nil)
  end)
end

local function fetch_count(ctx, count, cb, on_page)
  paging.fetch(ctx, {
    count = count,
    page_size = 50,
    on_page = on_page,
    fetch = function(offset, limit, page_cb) fetch_page(ctx, offset, limit, page_cb) end,
  }, cb)
end

return {
  name = "tracks",
  filetype = "spoil-tracks",
  fetch = function(ctx, cb)
    ctx.next_offset = 0
    ctx.exhausted = false
    fetch_count(
      ctx,
      config.options.tracks.initial,
      function(err, items)
        cb(err, err and nil or { items = items })
      end,
      function(items)
        cb(nil, { items = items, partial = true })
      end
    )
  end,
  fetch_more = function(ctx, cb)
    if ctx.exhausted then return cb(nil, { items = {} }) end
    fetch_count(
      ctx,
      config.options.tracks.more,
      function(err, items)
        cb(err, err and nil or { items = items })
      end
    )
  end,
  format = function(items)
    local rows = {}
    for _, item in ipairs(items) do
      local track = track_of(item)
      if track then
        rows[#rows + 1] = {
          { text = track.name or "?", hl = "SpoilTrackTitle" },
          { text = duration_of(track), hl = "SpoilTrackDuration", align = "right" },
          { text = artists_of(track), hl = "SpoilTrackArtist" },
          { text = track.album and track.album.name or "?", hl = "SpoilTrackAlbum" },
        }
      else
        rows[#rows + 1] = { { text = "(unavailable)", hl = "SpoilMuted" } }
      end
    end

    local lines, highlights = format.table(rows, { max_width = { 40, 6, 24, 24 } })
    return { lines = lines, highlights = highlights }
  end,
  keymaps = {
    {
      "o",
      function(view, ctx)
        local track = selected_track(ctx)
        if not track then return end
        if track.album and track.album.uri then
          require("spoil").play_context(track.album.uri)
        elseif track.uri then
          require("spoil").play_track(track)
        end
      end,
    },
    {
      "<CR>",
      function(view, ctx)
        local track = selected_track(ctx)
        if not track or not track.uri then return end
        require("spoil").play_track(track)
      end,
    },
    {
      "<BS>",
      function(view, ctx)
        ctx.pop_view()
      end,
    },
    {
      "a",
      function(view, ctx)
        if selected_track(ctx) then require("spoil").queue_selected() end
      end,
    },
    {
      "r",
      function(view, ctx)
        ctx.refresh()
      end,
    },
    {
      "q",
      function(view, ctx)
        ctx.close()
      end,
    },
  },
}
