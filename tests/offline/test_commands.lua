local H = dofile("tests/helpers.lua")
local child = H.new_child()
local T = MiniTest.new_set(H.setup(child))
local eq = MiniTest.expect.equality

T["registers commands and dispatches playback actions"] = function()
  local r = child.lua_get([[(function()
    local spoil = require("spoil")
    local user = require("spoil.user_api")
    local command = require("spoil.command")

    local called = {}
    local auth_alias = spoil.auth == spoil.login
    for _, name in ipairs({ "login", "logout", "queue_selected", "select_device", "open_liked" }) do
      user[name] = function() called[#called + 1] = name end
    end
    local search_term
    user.search = function(term)
      called[#called + 1] = "search"
      search_term = term
    end

    command.setup()
    local completion = command.complete("", "Spoil ", 0)

    command.dispatch({ fargs = { "login" } })
    command.dispatch({ fargs = { "logout" } })
    command.dispatch({ fargs = { "queue" } })
    command.dispatch({ fargs = { "device" } })
    command.dispatch({ fargs = { "liked" } })
    command.dispatch({ fargs = { "search", "two", "words" } })

    return {
      completion = completion,
      called = called,
      has_login = type(spoil.login) == "function",
      auth_alias = auth_alias,
      search_term = search_term,
    }
  end)()]])

  eq(vim.tbl_contains(r.completion, "login"), true)
  eq(vim.tbl_contains(r.completion, "logout"), true)
  eq(vim.tbl_contains(r.completion, "device"), true)
  eq(vim.tbl_contains(r.completion, "queue"), true)
  eq(vim.tbl_contains(r.completion, "liked"), true)
  eq(vim.tbl_contains(r.completion, "search"), true)
  eq(vim.tbl_contains(r.completion, "auth"), false)
  eq(r.called, { "login", "logout", "queue_selected", "select_device", "open_liked", "search" })
  eq(r.search_term, "two words")
  eq(r.has_login, true)
  eq(r.auth_alias, true)
end

return T
