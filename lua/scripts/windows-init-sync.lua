-- Sync only the primary config from WSL, even when editing it from full-init.lua.
if vim.env.NVIM_APPNAME == 'nvim-remote' then return end

local windows_dir = '/mnt/c/Users/EGravett/AppData/Local/nvim/'
local source = vim.fs.joinpath(vim.fn.stdpath 'config', 'init.lua')

vim.api.nvim_create_autocmd('BufWritePost', {
  pattern = source,
  desc = 'Copy the primary init.lua to Windows Neovim on save',
  callback = function(ev)
    if ev.match ~= source or vim.fn.isdirectory(windows_dir) ~= 1 then return end

    local ok, err = vim.uv.fs_copyfile(source, windows_dir .. 'init.lua')
    if ok then
      vim.notify('Synced init.lua to Windows Neovim!', vim.log.levels.INFO)
    else
      vim.notify('Failed to sync init.lua to Windows: ' .. tostring(err), vim.log.levels.ERROR)
    end
  end,
})
