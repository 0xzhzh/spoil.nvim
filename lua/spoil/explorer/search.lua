local api = require("spoil.api")
local config = require("spoil.config")
local tracks = require("spoil.explorer.tracks")

local PAGE_SIZE = 10
local MAX_OFFSET = 1000

local function fetch_count(ctx, count, cb)
  local items = {}
  local offset = ctx.next_offset or 0
  local remaining = math.max(0, count)

  local function step()
    if remaining <= 0 or ctx.exhausted then return cb(nil, { items = items }) end
    if offset > MAX_OFFSET then
      ctx.exhausted = true
      return cb(nil, { items = items })
    end

    local limit = math.min(PAGE_SIZE, remaining)
    api.search({ query = ctx.query, type = "track", limit = limit, offset = offset }, function(err, data)
      if err then return cb(err) end

      local result = data and data.tracks or {}
      local page = result.items or {}
      for _, track in ipairs(page) do
        items[#items + 1] = { track = track }
      end

      offset = offset + #page
      remaining = remaining - #page
      ctx.next_offset = offset
      if not result.next or #page == 0 then ctx.exhausted = true end
      step()
    end)
  end

  step()
end

return {
  name = "search",
  filetype = tracks.filetype,
  fetch = function(ctx, cb)
    if not ctx.query or ctx.query == "" then return cb(nil, { items = {} }) end

    ctx.next_offset = 0
    ctx.exhausted = false
    fetch_count(ctx, config.options.search.initial, cb)
  end,
  fetch_more = function(ctx, cb)
    if ctx.exhausted then return cb(nil, { items = {} }) end
    fetch_count(ctx, config.options.search.more, cb)
  end,
  format = tracks.format,
  keymaps = tracks.keymaps,
}
