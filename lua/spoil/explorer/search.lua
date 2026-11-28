local api = require("spoil.api")
local config = require("spoil.config")
local paging = require("spoil.paging")
local tracks = require("spoil.explorer.tracks")

local function fetch_page(ctx, offset, limit, cb)
  api.search({ query = ctx.query, type = "track", limit = limit, offset = offset }, function(err, data)
    if err then return cb(err) end

    local result = data and data.tracks or {}
    local items = {}
    for _, track in ipairs(result.items or {}) do
      items[#items + 1] = { track = track }
    end
    cb(nil, items, result.next ~= nil)
  end)
end

local function fetch_count(ctx, count, cb, on_page)
  paging.fetch(ctx, {
    count = count,
    page_size = 10,
    max_offset = 1000,
    on_page = on_page,
    fetch = function(offset, limit, page_cb) fetch_page(ctx, offset, limit, page_cb) end,
  }, cb)
end

return {
  name = "search",
  filetype = tracks.filetype,
  fetch = function(ctx, cb)
    if not ctx.query or ctx.query == "" then return cb(nil, { items = {} }) end

    ctx.next_offset = 0
    ctx.exhausted = false
    fetch_count(
      ctx,
      config.options.search.initial,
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
      config.options.search.more,
      function(err, items)
        cb(err, err and nil or { items = items })
      end
    )
  end,
  format = tracks.format,
  keymaps = tracks.keymaps,
}
