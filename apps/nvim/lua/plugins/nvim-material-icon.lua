return {
  "Mirsmog/real-icons.nvim",
  build = ":RealIcons install",
  opts = {
    integrations = {
      neo_tree = true, -- Enable the integrations you actually use
      -- nvim_tree = true,
      telescope = true,
      -- fzf_lua = true,
      -- lualine = true,
      bufferline = true,
    },
  },
}
