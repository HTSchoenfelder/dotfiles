return {
  {
    "folke/snacks.nvim",
    keys = {
      { "<C-p>", LazyVim.pick("files"), desc = "Find Files (Root Dir)" },
      {
        "<C-S-p>",
        function()
          Snacks.picker.commands()
        end,
        desc = "Command Palette",
      },
    },
    opts = {
      lazygit = {
        configure = false,
      },
      picker = {
        sources = {
          explorer = {
            hidden = true,
            layout = {
              hidden = { "input" },
              auto_hide = { "input" },
              layout = { position = "left", width = 35, min_width = 35 },
            },
            formatters = { file = { git_status_hl = true } },
            icons = { git = { modified = "M" } },
            format = function(item, picker)
              local parts = Snacks.picker.format.file(item, picker)
              local visible = not item.dir
                and vim.api.nvim_win_is_valid(picker.main)
                and vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(picker.main)) == Snacks.picker.util.path(item)

              local name_hl = item.dir and "DotfilesExplorerFolderName" or visible and "DotfilesExplorerVisibleName"
              local folder_toggle_index = 1

              for index, part in ipairs(parts) do
                if part[2] == "SnacksPickerTree" then
                  part[2] = "DotfilesExplorerTree"
                  if item.dir then
                    -- Use the folder's branch cells for its toggle marker.
                    local branch = item.last and picker.opts.icons.tree.last or picker.opts.icons.tree.middle
                    part[1] = part[1]:sub(1, #part[1] - #branch)
                    folder_toggle_index = index + 1
                  end
                elseif part.field == "file" and name_hl then
                  part[2] = { part[2], name_hl }
                end
              end
              if item.dir then
                local toggle = item.open and "▾ " or "▸ "
                table.insert(parts, folder_toggle_index, { toggle, "DotfilesExplorerFolderToggle", virtual = true })
              end
              table.insert(parts, 1, { visible and "▶ " or "  ", "DotfilesExplorerVisibleFile", virtual = true })
              return parts
            end,
            config = function(opts)
              opts = require("snacks.picker.source.explorer").setup(opts)
              local on_show = opts.on_show
              opts.on_show = function(picker)
                if on_show then
                  on_show(picker)
                end
                local visible = vim.api.nvim_win_get_buf(picker.main)
                picker.list.win:on({ "BufWinEnter", "WinEnter" }, function()
                  vim.schedule(function()
                    if picker.closed or not vim.api.nvim_win_is_valid(picker.main) then
                      return
                    end
                    local buf = vim.api.nvim_win_get_buf(picker.main)
                    if buf ~= visible then
                      visible = buf
                      picker.list:update({ force = true })
                    end
                  end)
                end)
              end
              return opts
            end,
            actions = {
              explorer_show_file = function(picker, item)
                if not item then
                  return
                end
                if item.dir then
                  return picker:action("confirm")
                end
                local path = Snacks.picker.util.path(item)
                if path and vim.api.nvim_win_is_valid(picker.main) then
                  vim.api.nvim_win_set_buf(picker.main, vim.fn.bufadd(path))
                end
              end,
              explorer_cancel_filter = function(picker)
                picker.input:set("", "")
                picker:action("focus_list")
              end,
            },
            win = {
              input = { keys = { ["<Esc>"] = { "explorer_cancel_filter", mode = { "n", "i" } } } },
              list = { keys = { l = "explorer_show_file" } },
            },
          },
          files = {
            hidden = true,
          },
        },
      },
    },
  },
}
