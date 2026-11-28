local H = dofile("tests/helpers.lua")
local child = H.new_child()
local T = MiniTest.new_set(H.setup(child))
local eq = MiniTest.expect.equality

T["renders playlists and tracks and queues from the tracks view"] = function()
  local r = child.lua_get([==[(function()
    local api = require("spoil.api")
    local queued
    api.add_to_queue = function(opts, cb)
      queued = opts
      cb(nil, {})
    end
    api.my_playlists = function(_, cb)
      cb(nil, {
        items = {
          {
            id = "p1",
            name = "Mix",
            uri = "spotify:playlist:p1",
            public = false,
            owner = { display_name = "alice" },
            tracks = { total = 2 },
          },
        },
        total = 1,
      })
    end
    api.playlist_items = function(_, cb)
      cb(nil, {
        items = {
          {
            track = {
              name = "Song",
              uri = "spotify:track:1",
              artists = { { name = "Artist" } },
              album = { name = "Album" },
              duration_ms = 222000,
            },
          },
        },
        total = 1,
      })
    end

    local explorer = require("spoil.explorer")
    explorer.open_playlists()
    local playlists_buf = vim.api.nvim_get_current_buf()
    local ns = vim.api.nvim_get_namespaces()["spoil.explorer"]
    local groups = {}
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(playlists_buf, ns, 0, -1, { details = true })) do
      groups[#groups + 1] = mark[4].hl_group
    end
    local playlists = {
      name = vim.api.nvim_buf_get_name(playlists_buf),
      filetype = vim.bo[playlists_buf].filetype,
      lines = vim.api.nvim_buf_get_lines(playlists_buf, 0, -1, false),
      selected = explorer.get_selected_playlist(),
      highlights = groups,
    }

    explorer.open_playlist("p1")
    local tracks_buf = vim.api.nvim_get_current_buf()
    local tracks = {
      name = vim.api.nvim_buf_get_name(tracks_buf),
      filetype = vim.bo[tracks_buf].filetype,
      lines = vim.api.nvim_buf_get_lines(tracks_buf, 0, -1, false),
      selected = explorer.get_selected_track(),
    }

    local keys = {}
    for _, km in ipairs(require("spoil.explorer.tracks").keymaps) do keys[km[1]] = km[2] end
    local track = { uri = "spotify:track:1" }
    keys["a"]({}, { selected_item = function() return { track = track } end })

    return { playlists = playlists, tracks = tracks, has_a = keys["a"] ~= nil, queued = queued }
  end)()]==])

  eq(r.playlists.name, "spoil://playlist")
  eq(r.playlists.filetype, "spoil-playlists")
  eq(r.playlists.lines, { "Mix  2  private  alice" })
  eq(r.playlists.selected.id, "p1")
  eq(r.playlists.selected.name, "Mix")
  eq(r.playlists.highlights, {
    "SpoilPlaylistName",
    "SpoilPlaylistCount",
    "SpoilPlaylistVisibility",
    "SpoilPlaylistOwner",
  })

  eq(r.tracks.name, "spoil://playlist/p1")
  eq(r.tracks.filetype, "spoil-tracks")
  eq(r.tracks.lines, { "Song  3:42  Artist  Album" })
  eq(r.tracks.selected.uri, "spotify:track:1")
  eq(r.has_a, true)
  eq(r.queued, { uri = "spotify:track:1" })
end

T["renders playlist counts and metadata"] = function()
  local r = child.lua_get([[(function()
    local playlists = require("spoil.explorer.playlists")
    local function render(item)
      return playlists.format({ item }).lines[1]
    end
    return {
      items = render({ name = "Items", items = { total = 3 }, public = true, owner = { display_name = "me" } }),
      tracks = render({ name = "Tracks", tracks = { total = 4 }, public = false, owner = { display_name = "you" } }),
      missing = render({ name = "Missing" }),
    }
  end)()]])

  eq(r.items, "Items  3  public  me")
  eq(r.tracks, "Tracks  4  private  you")
  eq(r.missing, "Missing  ?  ?  ?")
end

T["renders track metadata and durations"] = function()
  local r = child.lua_get([[(function()
    local tracks = require("spoil.explorer.tracks")
    local function render(item)
      return tracks.format({ item }).lines[1]
    end
    return {
      normal = render({
        track = {
          name = "Song",
          artists = { { name = "A" }, { name = "B" } },
          album = { name = "Album" },
          duration_ms = 222000,
        },
      }),
      missing = render({ track = { name = "Song" } }),
      unavailable = render({}),
    }
  end)()]])

  eq(r.normal, "Song  3:42  A, B  Album")
  eq(r.missing, "Song  ?  ?  ?")
  eq(r.unavailable, "(unavailable)")
end

T["explains forbidden playlist reads"] = function()
  local r = child.lua_get([[(function()
    local api = require("spoil.api")
    local notify = require("spoil.notify")
    local messages = {}
    notify.backend = function(msg, level) messages[#messages + 1] = { msg = msg, level = level } end
    api.playlist_items = function(_, cb) cb({ status = 403, msg = "Forbidden" }) end

    require("spoil.explorer").open_playlist("p1")
    vim.wait(1000, function() return #messages > 0 end)
    return {
      message = messages[1],
      expected = require("spoil.error").messages.playlist_forbidden,
      ERROR = vim.log.levels.ERROR,
    }
  end)()]])

  eq(r.message.msg, "Spoil: " .. r.expected)
  eq(r.message.level, r.ERROR)
end

T["hides playlists that cannot be opened"] = function()
  local r = child.lua_get([[(function()
    local api = require("spoil.api")
    api.current_user = function(_, cb) cb(nil, { id = "me" }) end
    api.my_playlists = function(_, cb)
      cb(nil, {
        items = {
          { id = "own", name = "Own", owner = { id = "me" }, tracks = { total = 1 } },
          { id = "shared", name = "Shared", owner = { id = "other" }, collaborative = true, tracks = { total = 2 } },
          { id = "other", name = "Other", owner = { id = "other" }, tracks = { total = 3 } },
        },
        total = 3,
      })
    end

    require("spoil.explorer").open_playlists()
    local buf = vim.api.nvim_get_current_buf()
    return vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  end)()]])

  eq(#r, 2)
  eq(r[1]:find("Own", 1, true) ~= nil, true)
  eq(r[2]:find("Shared", 1, true) ~= nil, true)
end

T["renders liked songs"] = function()
  local r = child.lua_get([==[(function()
    local api = require("spoil.api")
    api.saved_tracks = function(_, cb)
      cb(nil, {
        items = {
          {
            track = {
              name = "Song",
              uri = "spotify:track:1",
              artists = { { name = "Artist" } },
              album = { name = "Album" },
              duration_ms = 222000,
            },
          },
        },
        total = 1,
      })
    end

    local explorer = require("spoil.explorer")
    explorer.open_liked()
    local buf = vim.api.nvim_get_current_buf()
    return {
      name = vim.api.nvim_buf_get_name(buf),
      filetype = vim.bo[buf].filetype,
      lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false),
      selected = explorer.get_selected_track(),
    }
  end)()]==])

  eq(r.name, "spoil://liked")
  eq(r.filetype, "spoil-tracks")
  eq(r.lines, { "Song  3:42  Artist  Album" })
  eq(r.selected.uri, "spotify:track:1")
end

T["renders track search results"] = function()
  local r = child.lua_get([==[(function()
    local api = require("spoil.api")
    local seen
    api.search = function(opts, cb)
      seen = opts
      cb(nil, {
        tracks = {
          items = {
            {
              name = "Song",
              uri = "spotify:track:1",
              artists = { { name = "Artist" } },
              album = { name = "Album" },
              duration_ms = 222000,
            },
          },
        },
      })
    end

    local explorer = require("spoil.explorer")
    explorer.open_search("a b")
    local buf = vim.api.nvim_get_current_buf()
    return {
      name = vim.api.nvim_buf_get_name(buf),
      filetype = vim.bo[buf].filetype,
      lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false),
      selected = explorer.get_selected_track(),
      seen = seen,
    }
  end)()]==])

  eq(r.name, "spoil://search?q=a+b")
  eq(r.filetype, "spoil-tracks")
  eq(r.lines, { "Song  3:42  Artist  Album" })
  eq(r.selected.uri, "spotify:track:1")
  eq(r.seen, { query = "a b", type = "track", limit = 10, offset = 0 })
end

T["fetches search results in configurable batches"] = function()
  local r = child.lua_get([==[(function()
    local api = require("spoil.api")
    local config = require("spoil.config")
    local offsets = {}
    api.search = function(opts, cb)
      offsets[#offsets + 1] = opts.offset
      local items = {}
      for i = 1, opts.limit do
        local n = opts.offset + i
        items[#items + 1] = {
          name = "Song " .. n,
          uri = "spotify:track:" .. n,
          artists = { { name = "Artist" } },
          album = { name = "Album" },
          duration_ms = 1000,
        }
      end
      cb(nil, { tracks = { items = items, next = "next", total = 100 } })
    end

    local explorer = require("spoil.explorer")
    explorer.open_search("song")
    local buf = vim.api.nvim_get_current_buf()
    local initial = vim.api.nvim_buf_line_count(buf)
    explorer.show_more()
    local more = vim.api.nvim_buf_line_count(buf)

    return {
      initial = initial,
      more = more,
      offsets = offsets,
      configured = config.options.search,
    }
  end)()]==])

  eq(r.configured, { initial = 40, more = 20 })
  eq(r.initial, 41)
  eq(r.more, 61)
  eq(r.offsets, { 0, 10, 20, 30, 40, 50 })
end

T["fetches playlist tracks in configurable batches"] = function()
  local r = child.lua_get([==[(function()
    local api = require("spoil.api")
    local config = require("spoil.config")
    local offsets = {}
    api.playlist_items = function(opts, cb)
      offsets[#offsets + 1] = opts.offset
      local items = {}
      for i = 1, opts.limit do
        local n = opts.offset + i
        items[#items + 1] = {
          item = {
            name = "Track " .. n,
            uri = "spotify:track:" .. n,
            artists = { { name = "Artist" } },
            album = { name = "Album" },
            duration_ms = 1000,
          },
        }
      end
      cb(nil, { items = items, next = "next", total = 1000 })
    end

    local explorer = require("spoil.explorer")
    explorer.open_playlist("p1")
    local buf = vim.api.nvim_get_current_buf()
    local initial = vim.api.nvim_buf_line_count(buf)
    local last_line = vim.api.nvim_buf_get_lines(buf, initial - 1, initial, false)[1]
    local ns = vim.api.nvim_get_namespaces()["spoil.explorer"]
    local sentinel_hl
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })) do
      if mark[2] == initial - 1 then sentinel_hl = mark[4].hl_group end
    end

    vim.api.nvim_win_set_cursor(0, { initial, 0 })
    for _, map in ipairs(vim.api.nvim_buf_get_keymap(buf, "n")) do
      if map.lhs == "<CR>" then map.callback() end
    end
    local more = vim.api.nvim_buf_line_count(buf)

    return {
      initial = initial,
      more = more,
      offsets = offsets,
      configured = config.options.tracks,
      last_line = last_line,
      sentinel_hl = sentinel_hl,
    }
  end)()]==])

  eq(r.configured, { initial = 200, more = 40 })
  eq(r.initial, 201)
  eq(r.more, 241)
  eq(r.offsets, { 0, 50, 100, 150, 200 })
  eq(r.last_line, "show more tracks")
  eq(r.sentinel_hl, "SpoilFooter")
end

T["shows a loading footer while paged views fetch"] = function()
  local r = child.lua_get([==[(function()
    local api = require("spoil.api")
    local config = require("spoil.config")
    config.options.tracks.initial = 1
    config.options.tracks.more = 1

    local pending = {}
    api.playlist_items = function(opts, cb)
      pending[#pending + 1] = { opts = opts, cb = cb }
    end

    local explorer = require("spoil.explorer")
    explorer.open_playlist("p1")
    local buf = vim.api.nvim_get_current_buf()
    local function last_line()
      local count = vim.api.nvim_buf_line_count(buf)
      return vim.api.nvim_buf_get_lines(buf, count - 1, count, false)[1]
    end

    local initial = last_line()
    pending[1].cb(nil, {
      items = {
        { item = { name = "One", uri = "spotify:track:1", artists = {}, album = {} } },
      },
      next = "next",
      total = 2,
    })
    local loaded = last_line()

    explorer.show_more()
    local loading_more = last_line()
    pending[2].cb(nil, {
      items = {
        { item = { name = "Two", uri = "spotify:track:2", artists = {}, album = {} } },
      },
      next = "next",
      total = 2,
    })
    local more_loaded = last_line()

    return {
      initial = initial,
      loaded = loaded,
      loading_more = loading_more,
      more_loaded = more_loaded,
    }
  end)()]==])

  eq(r.initial, "loading tracks...")
  eq(r.loaded, "show more tracks")
  eq(r.loading_more, "loading tracks...")
  eq(r.more_loaded, "show more tracks")
end

T["shows a loading footer while playlists fetch"] = function()
  local r = child.lua_get([==[(function()
    local api = require("spoil.api")
    local pending
    api.my_playlists = function(_, cb) pending = cb end

    local explorer = require("spoil.explorer")
    explorer.open_playlists()
    local buf = vim.api.nvim_get_current_buf()
    local count = vim.api.nvim_buf_line_count(buf)
    local loading = vim.api.nvim_buf_get_lines(buf, count - 1, count, false)[1]

    pending(nil, {
      items = { { id = "p1", name = "Mix", uri = "spotify:playlist:p1", tracks = { total = 1 } } },
      total = 1,
    })
    count = vim.api.nvim_buf_line_count(buf)
    local loaded = vim.api.nvim_buf_get_lines(buf, count - 1, count, false)[1]

    return { loading = loading, loaded = loaded }
  end)()]==])

  eq(r.loading, "loading playlists...")
  eq(r.loaded, "Mix  1  ?  ?")
end

T["renders playlist tracks as pages arrive"] = function()
  local r = child.lua_get([==[(function()
    local api = require("spoil.api")
    local config = require("spoil.config")
    config.options.tracks.initial = 100

    local pending = {}
    api.playlist_items = function(opts, cb)
      pending[#pending + 1] = { opts = opts, cb = cb }
    end

    local explorer = require("spoil.explorer")
    explorer.open_playlist("p1")
    local buf = vim.api.nvim_get_current_buf()
    local function last_line()
      local count = vim.api.nvim_buf_line_count(buf)
      return vim.api.nvim_buf_get_lines(buf, count - 1, count, false)[1]
    end
    local function page(offset, next)
      local items = {}
      for i = 1, 50 do
        local n = offset + i
        items[#items + 1] = {
          item = {
            name = "Track " .. n,
            uri = "spotify:track:" .. n,
            artists = { { name = "Artist" } },
            album = { name = "Album" },
            duration_ms = 1000,
          },
        }
      end
      pending[#pending].cb(nil, { items = items, next = next, total = 100 })
    end

    local loading = last_line()
    page(0, "next")
    local after_first = vim.api.nvim_buf_line_count(buf)
    local first_last = last_line()
    page(50, nil)
    local after_second = vim.api.nvim_buf_line_count(buf)
    local second_last = last_line()

    return {
      loading = loading,
      after_first = after_first,
      first_last = first_last,
      after_second = after_second,
      second_last = second_last,
    }
  end)()]==])

  eq(r.loading, "loading tracks...")
  eq(r.after_first, 51)
  eq(r.first_last, "loading tracks...")
  eq(r.after_second, 100)
  eq(r.second_last:find("Track 100", 1, true) ~= nil, true)
end

T["background re-render leaves other windows' cursors alone"] = function()
  local r = child.lua_get([==[(function()
    local api = require("spoil.api")
    local pending
    api.my_playlists = function(_, cb) pending = cb end

    local explorer = require("spoil.explorer")
    explorer.open_playlists()

    -- User switches to another split while the fetch is in flight
    vim.cmd("vsplit")
    local file_buf = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_lines(file_buf, 0, -1, false, { "a", "b", "c", "d", "e" })
    vim.api.nvim_set_current_buf(file_buf)
    vim.api.nvim_win_set_cursor(0, { 4, 0 })
    local file_win = vim.api.nvim_get_current_win()

    -- Background fetch resolves while the file buffer is current
    pending(nil, {
      items = {
        { id = "p1", name = "One", uri = "spotify:playlist:p1", tracks = { total = 1 } },
        { id = "p2", name = "Two", uri = "spotify:playlist:p2", tracks = { total = 2 } },
      },
      total = 2,
    })

    local playlists_buf = vim.fn.bufnr("spoil://playlist")
    local spoil_wins = vim.fn.win_findbuf(playlists_buf)
    return {
      file_line = vim.api.nvim_win_get_cursor(file_win)[1],
      spoil_line = spoil_wins[1] and vim.api.nvim_win_get_cursor(spoil_wins[1])[1] or -1,
      spoil_lines = vim.api.nvim_buf_line_count(playlists_buf),
    }
  end)()]==])

  eq(r.file_line, 4)
  eq(r.spoil_line, 1)
  eq(r.spoil_lines, 2)
end

T["cleans up per-buffer autocmd groups"] = function()
  local r = child.lua_get([[(function()
    local api = require("spoil.api")
    api.my_playlists = function(_, cb) cb(nil, { items = {}, total = 0 }) end

    local explorer = require("spoil.explorer")
    explorer.open_playlists()
    local buf = vim.api.nvim_get_current_buf()
    local group = "spoil_explorer_" .. buf
    local before = #vim.api.nvim_get_autocmds({ group = group })

    vim.api.nvim_buf_delete(buf, { force = true })
    local deleted = vim.wait(1000, function()
      return not pcall(vim.api.nvim_get_autocmds, { group = group })
    end)

    return { before = before, deleted = deleted }
  end)()]])

  eq(r.before > 0, true)
  eq(r.deleted, true)
end

return T
