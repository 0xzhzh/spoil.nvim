local M = {}

---@class spoil.PagingState
---@field next_offset? integer
---@field exhausted? boolean

--- Fetch up to `count` items from a paged source.
---@param ctx spoil.PagingState
---@param opts { count: integer, page_size: integer, max_offset?: integer, on_page?: fun(items: table[]) }
---@param opts.fetch fun(offset: integer, limit: integer, cb: fun(err: any, items?: table[], has_next?: boolean))
---@param cb fun(err: any, items: table[])
function M.fetch(ctx, opts, cb)
  local items = {}
  local offset = ctx.next_offset or 0
  local remaining = math.max(0, opts.count or 0)
  local max_offset = opts.max_offset or math.huge

  local function step()
    if remaining <= 0 or ctx.exhausted then return cb(nil, items) end
    if offset > max_offset then
      ctx.exhausted = true
      return cb(nil, items)
    end

    local limit = math.min(opts.page_size, remaining)
    opts.fetch(offset, limit, function(err, page, has_next)
      if err then return cb(err, items) end
      page = page or {}
      for _, item in ipairs(page) do
        items[#items + 1] = item
      end
      if opts.on_page then opts.on_page(items) end

      offset = offset + #page
      remaining = remaining - #page
      ctx.next_offset = offset
      if not has_next or #page == 0 then ctx.exhausted = true end
      step()
    end)
  end

  step()
end

return M
