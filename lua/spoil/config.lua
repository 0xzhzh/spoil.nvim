local M = {}

M.defaults = {
  auth = {
    client_id = nil,
    auto_auth = true,
    open_browser = true,
    clipboard = true,
    port = 12676,
    timeout = 300,
    scopes = {
      "playlist-read-private",
      "playlist-read-collaborative",
      "playlist-modify-public",
      "playlist-modify-private",
      "user-read-currently-playing",
      "user-read-playback-state",
      "user-modify-playback-state",
      "user-read-recently-played",
      "user-read-playback-position",
      "user-library-read",
      "user-library-modify",
      "user-follow-read",
      "user-follow-modify",
      "user-top-read",
      "user-read-email",
    },
  },
  notify = {
    backend = "native",
  },
  search = {
    initial = 40,
    more = 20,
  },
  tracks = {
    initial = 200,
    more = 40,
  },
  statusline = {
    sep = " | ",
    fmt = { "artist", "title" },
    not_playing = "",
    interval = 5000,
    timeout = 4,
  },
}

M.options = vim.deepcopy(M.defaults)

function M.setup(opts)
  M.options = vim.tbl_deep_extend("force", M.defaults, opts or {})
end

return M
