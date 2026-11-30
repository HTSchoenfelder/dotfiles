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
            layout = { layout = { position = "left", width = 30, min_width = 30 } },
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
            },
            win = { list = { keys = { l = "explorer_show_file" } } },
          },
          files = {
            hidden = true,
          },
        },
      },
    },
  },
}
