local renderer = require("neo-tree.ui.renderer")
local manager = require("neo-tree.sources.manager")
local events = require("neo-tree.events")
local utils = require("neo-tree.utils")

local M = {
   name = "git_changes",
   display_name = "Git",
}

M.sections = {
   { id = "merge", label = "Merge Changes" },
   { id = "staged", label = "Staged Changes" },
   { id = "unstaged", label = "Changes" },
}

---@param out string
---@return table<string, { path: string, orig: string?, status: string }[]>
local function parse_status(out)
   local groups = { merge = {}, staged = {}, unstaged = {} }
   local fields = vim.split(out, "\0", { plain = true })
   local i = 1
   while i <= #fields do
      local field = fields[i]
      if #field >= 4 and not vim.startswith(field, "!!") then
         local x, y, path = field:sub(1, 1), field:sub(2, 2), field:sub(4)
         local orig
         if x == "R" or x == "C" or y == "R" or y == "C" then
            -- With -z, git prints the original path of a rename or copy as the next field.
            i = i + 1
            orig = fields[i]
         end
         local xy = x .. y
         if xy == "??" then
            table.insert(groups.unstaged, { path = path, status = "U" })
         elseif xy:find("U") or xy == "AA" or xy == "DD" then
            table.insert(groups.merge, { path = path, status = "C" })
         else
            if x ~= " " then table.insert(groups.staged, { path = path, orig = orig, status = x }) end
            if y ~= " " then table.insert(groups.unstaged, { path = path, status = y }) end
         end
      end
      i = i + 1
   end
   for _, entries in pairs(groups) do
      table.sort(entries, function(a, b) return a.path < b.path end)
   end
   return groups
end

local function build_nodes(state, root, groups)
   local root_node = {
      id = root,
      name = vim.fn.fnamemodify(root, ":~"),
      path = root,
      type = "directory",
      loaded = true,
      children = {},
   }
   local prev_rendered, rendered = state.rendered_ids or {}, {}
   local expand_ids = { root }
   local function expand_if_new(id)
      rendered[id] = true
      if not prev_rendered[id] then table.insert(expand_ids, id) end
   end

   for _, section in ipairs(M.sections) do
      local entries = groups[section.id]
      if #entries > 0 then
         local section_id = "section:" .. section.id
         local function file_node(entry, grouped)
            return {
               id = section.id .. ":" .. entry.path,
               name = vim.fs.basename(entry.path),
               path = root .. "/" .. entry.path,
               type = "file",
               extra = {
                  section = section.id,
                  status = entry.status,
                  rel = entry.path,
                  orig = entry.orig,
                  grouped = grouped,
               },
            }
         end

         local by_dir, dirs = {}, {}
         for _, entry in ipairs(entries) do
            local dir = vim.fs.dirname(entry.path)
            if not by_dir[dir] then
               by_dir[dir] = {}
               table.insert(dirs, dir)
            end
            table.insert(by_dir[dir], entry)
         end
         table.sort(dirs)

         local children, dir_group_nodes = {}, {}
         for _, dir in ipairs(dirs) do
            local dir_entries = by_dir[dir]
            local stays_flat = dir == "." or #dir_entries == 1
            if stays_flat then
               for _, entry in ipairs(dir_entries) do
                  table.insert(children, file_node(entry, false))
               end
            else
               local group_id = section.id .. ":dir:" .. dir
               local group_children = {}
               for _, entry in ipairs(dir_entries) do
                  table.insert(group_children, file_node(entry, true))
               end
               table.insert(dir_group_nodes, {
                  id = group_id,
                  name = dir,
                  path = root .. "/" .. dir,
                  type = "directory",
                  loaded = true,
                  children = group_children,
                  extra = { section = section.id, entries = dir_entries, is_group = true },
               })
               expand_if_new(group_id)
            end
         end
         vim.list_extend(children, dir_group_nodes)
         table.insert(root_node.children, {
            id = section_id,
            name = section.label,
            path = root,
            type = "directory",
            loaded = true,
            children = children,
            extra = { section = section.id, entries = entries },
         })
         expand_if_new(section_id)
      end
   end

   if #root_node.children == 0 then
      table.insert(root_node.children, { id = "message:clean", name = "No changes", type = "message" })
   end
   state.rendered_ids = rendered
   state.default_expanded_nodes = expand_ids
   return root_node
end

local function show_message(state, text)
   renderer.show_nodes({ { id = "message", name = text, type = "message" } }, state)
end

---@param state neotree.State
M.navigate = function(state, path, path_to_reveal, callback, async)
   state.path = path or state.path or vim.fn.getcwd()
   state.dirty = false
   if state.loading then return end
   state.loading = true

   local function finish(fn)
      vim.schedule(function()
         state.loading = false
         fn()
         if type(callback) == "function" then callback() end
      end)
   end

   vim.system({ "git", "rev-parse", "--show-toplevel" }, { cwd = state.path, text = true }, function(top)
      if top.code ~= 0 then
         state.git_root = nil
         return finish(function() show_message(state, "Not a git repository") end)
      end
      local root = vim.trim(top.stdout)
      vim.system(
         { "git", "status", "--porcelain=v1", "-z", "--untracked-files=all" },
         { cwd = root, text = true },
         function(status)
            finish(function()
               if status.code ~= 0 then return show_message(state, "git status failed") end
               state.git_root = root
               renderer.show_nodes({ build_nodes(state, root, parse_status(status.stdout)) }, state)
            end)
         end
      )
   end)
end

M.refresh = function() manager.refresh(M.name) end

M.default_config = {
   window = { mappings = {} },
   renderers = {
      directory = {
         { "indent" },
         { "icon" },
         { "name" },
      },
      file = {
         { "indent" },
         { "icon" },
         {
            "container",
            content = {
               { "name", zindex = 10 },
               { "parent_dir", zindex = 10 },
               { "change_status", zindex = 20, align = "right" },
            },
         },
      },
      message = {
         { "indent", with_markers = false },
         { "name", highlight = "NeoTreeMessage" },
      },
   },
}

M.setup = function(config, global_config)
   manager.subscribe(M.name, { event = events.GIT_EVENT, handler = M.refresh })
   manager.subscribe(M.name, { event = events.VIM_DIR_CHANGED, handler = M.refresh })
   manager.subscribe(M.name, {
      event = events.VIM_BUFFER_CHANGED,
      handler = function(args)
         if utils.is_real_file(args.afile) then M.refresh() end
      end,
   })

   local group = vim.api.nvim_create_augroup("neo_tree_git_changes", { clear = true })

   -- Index changes made outside neo-tree: gitsigns hunk staging, lazygit, a shell in another pane.
   vim.api.nvim_create_autocmd("User", { group = group, pattern = "GitSignsChanged", callback = M.refresh })
   vim.api.nvim_create_autocmd({ "FocusGained", "TermClose" }, { group = group, callback = M.refresh })

   -- Redraw on resize, because paths are shortened to the window width.
   vim.api.nvim_create_autocmd("WinResized", {
      group = group,
      callback = function()
         local state = manager.get_state(M.name)
         if state.winid and vim.tbl_contains(vim.v.event.windows, state.winid) then manager.redraw(M.name) end
      end,
   })
end

return M
