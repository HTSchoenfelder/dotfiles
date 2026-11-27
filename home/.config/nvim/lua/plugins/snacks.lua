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
            layout = { layout = { position = "right" } },
          },
          files = {
            hidden = true,
          },
        },
      },
    },
  },
}
