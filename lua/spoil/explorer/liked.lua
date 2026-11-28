local api = require("spoil.api")
local config = require("spoil.config")
local paging = require("spoil.paging")
local tracks = require("spoil.explorer.tracks")

local function fetch_page(offset, limit, cb)
  api.saved_tracks({ limit = limit, offset = offset }, function(err, data)
    if err then return cb(err) end
    cb(nil, data and data.items or {}, data and data.next ~= nil)
  end)
end

local function fetch_count(ctx, count, cb, on_page)
  paging.fetch(ctx, {
    count = count,
    page_size = 50,
    on_page = on_page,
    fetch = function(offset, limit, page_cb) fetch_page(offset, limit, page_cb) end,
  }, cb)
end

return {
  name = "liked",
  filetype = tracks.filetype,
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
  format = tracks.format,
  keymaps = tracks.keymaps,
}
