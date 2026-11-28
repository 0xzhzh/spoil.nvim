local api = require("spoil.api")
local tracks = require("spoil.explorer.tracks")

return {
  name = "liked",
  filetype = tracks.filetype,
  fetch = function(_, cb)
    return api.saved_tracks(nil, cb)
  end,
  format = tracks.format,
  keymaps = tracks.keymaps,
}
