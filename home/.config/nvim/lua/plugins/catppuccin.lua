return {
  {
    "catppuccin/nvim",
    name = "catppuccin",
    opts = {
      custom_highlights = function(colors)
        return {
          DotfilesExplorerTree = { fg = colors.surface0 },
          DotfilesExplorerVisibleFile = { fg = colors.blue, bold = true },
          DotfilesExplorerVisibleName = { bold = true, underline = true },
          DotfilesExplorerFolderName = { bold = true },
          DotfilesExplorerFolderToggle = { fg = colors.overlay2 },
        }
      end,
    },
  },
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "catppuccin-mocha",
    },
  },
}
