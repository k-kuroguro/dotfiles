local cc = require("neo-tree.sources.common.commands")
local manager = require("neo-tree.sources.manager")
local events = require("neo-tree.events")
local inputs = require("neo-tree.ui.inputs")
local utils = require("neo-tree.utils")

local M = {}

local name = "git_changes"

---@return string? section, { rel: string, orig: string?, status: string }[]
local function collect_entries(nodes)
   local section, list = nil, {}
   for _, node in ipairs(nodes) do
      local extra = node.extra or {}
      section = section or extra.section
      if extra.entries then
         for _, entry in ipairs(extra.entries) do
            table.insert(list, { rel = entry.path, orig = entry.orig, status = entry.status, section = extra.section })
         end
      elseif extra.rel then
         table.insert(list, { rel = extra.rel, orig = extra.orig, status = extra.status, section = extra.section })
      end
   end
   return section, list
end

local function git(state, args)
   local result = vim.system(vim.list_extend({ "git" }, args), { cwd = state.git_root, text = true }):wait()
   if result.code ~= 0 then vim.notify(vim.trim(result.stderr), vim.log.levels.ERROR, { title = "git " .. args[1] }) end
   -- Also refreshes the built-in git_status source and the git signs in the filesystem tree.
   events.fire_event(events.GIT_EVENT)
end

local function paths(list, filter)
   local out = {}
   for _, entry in ipairs(list) do
      if filter(entry) then
         table.insert(out, entry.rel)
         if entry.orig then table.insert(out, entry.orig) end
      end
   end
   return out
end

local function stage(state, nodes)
   local _, list = collect_entries(nodes)
   local files = paths(list, function(e) return e.section ~= "staged" end)
   if #files > 0 then git(state, vim.list_extend({ "add", "-A", "--" }, files)) end
end

local function unstage(state, nodes)
   local _, list = collect_entries(nodes)
   local files = paths(list, function(e) return e.section == "staged" end)
   -- `git restore --staged` fails without HEAD, which is the case before the first commit. Use `git reset`.
   if #files > 0 then git(state, vim.list_extend({ "reset", "-q", "--" }, files)) end
end

local function toggle_stage(state, nodes)
   local section = collect_entries(nodes)
   if section == "staged" then
      unstage(state, nodes)
   else
      stage(state, nodes)
   end
end

local function discard(state, nodes)
   local _, list = collect_entries(nodes)
   local untracked = paths(list, function(e) return e.section == "unstaged" and e.status == "U" end)
   local tracked = paths(list, function(e) return e.section == "unstaged" and e.status ~= "U" end)
   local count = #untracked + #tracked
   if count == 0 then return end
   local msg = count == 1 and ("Discard changes in " .. (tracked[1] or untracked[1]) .. "?")
      or ("Discard changes in " .. count .. " files?")
   inputs.confirm(msg, function(confirmed)
      if not confirmed then return end
      if #tracked > 0 then git(state, vim.list_extend({ "restore", "--" }, tracked)) end
      if #untracked > 0 then git(state, vim.list_extend({ "clean", "-f", "-q", "--" }, untracked)) end
   end)
end

M.diff = function(state)
   local node = state.tree:get_node()
   local rel = node and node.extra and node.extra.rel
   local args = { "DiffviewOpen" }
   -- Use an absolute path. diffview resolves a relative --selected-file against the cwd, not the repo root.
   if rel and state.git_root then
      table.insert(args, "--selected-file=" .. vim.fn.fnameescape(state.git_root .. "/" .. rel))
   end
   if state.git_root then table.insert(args, "-C" .. vim.fn.fnameescape(state.git_root)) end
   vim.cmd(table.concat(args, " "))
end

local function current(state) return { (state.tree:get_node()) } end

M.stage = function(state) stage(state, current(state)) end
M.stage_visual = function(state, selected) stage(state, selected) end
M.unstage = function(state) unstage(state, current(state)) end
M.unstage_visual = function(state, selected) unstage(state, selected) end
M.toggle_stage = function(state) toggle_stage(state, current(state)) end
M.toggle_stage_visual = function(state, selected) toggle_stage(state, selected) end
M.discard = function(state) discard(state, current(state)) end
M.discard_visual = function(state, selected) discard(state, selected) end

M.refresh = utils.wrap(manager.refresh, name)

cc._add_common_commands(M)

return M
