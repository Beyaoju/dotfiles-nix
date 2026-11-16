-- <Esc> saves, so it lives with the autosave logic in vim_config.lua

-- select all
vim.keymap.set('n', '<C-a>', 'ggVG', { desc = 'Select All' })
vim.keymap.set('n', '<leader>n', '<cmd>enew<cr>', { desc = 'New Buffer' })
-- Snacks.bufdelete keeps the window layout; :bd would close the window too
vim.keymap.set('n', '<leader>x', function() Snacks.bufdelete() end, { desc = 'Close Buffer' })

-- keep the cursor centered while scrolling half a page
vim.keymap.set('n', '<C-d>', '<C-d>zz', { desc = 'Scroll Down and Center' })
vim.keymap.set('n', '<C-u>', '<C-u>zz', { desc = 'Scroll Up and Center' })

-- pasting over a selection no longer clobbers your clipboard
vim.keymap.set('x', 'p', 'P', { desc = 'Paste Without Yanking' })

-- move lines up/down (like Alt+Arrow in VSCode)
vim.keymap.set('n', '<A-j>', ':m .+1<CR>==', { desc = 'Move Line Down' })
vim.keymap.set('n', '<A-k>', ':m .-2<CR>==', { desc = 'Move Line Up' })
vim.keymap.set('v', '<A-j>', ":m '>+1<CR>gv=gv", { desc = 'Move Selection Down' })
vim.keymap.set('v', '<A-k>', ":m '<-2<CR>gv=gv", { desc = 'Move Selection Up' })

-- <leader>t is the test group: tt toggles test files in LSP references
-- (see plugins/lsp.lua), tf/tn run jest in a Snacks terminal.
-- mint:unit covers services/controllers/mint, ultra:unit everything else;
-- the wrong project runs zero tests and looks like a silent pass.
local function jest_project(file)
  local is_mint = file:match('/src/services/') or file:match('/src/controllers/')
      or file:match('/mint/')
  return is_mint and 'mint:unit' or 'ultra:unit'
end

-- The last terminal opened by tf/tn/tm, so <C-/> can toggle whichever one you
-- last used instead of being tied to a single command.
local last_term = nil

-- Snacks.terminal() is toggle semantics, keyed by command: running the same
-- file twice would find the existing window and hide it instead of re-running.
-- open() always creates, so close the previous run first and start a fresh one.
-- auto_close = false keeps the window up after jest exits, so a failure stays
-- on screen. (interactive defaults to true so the buffer still auto-inserts;
-- setting interactive = false also disables auto_insert/start_insert, which
-- leaves the terminal stuck in terminal-normal mode and unable to receive
-- typed input when toggled back into.)
local function run_jest(args)
  if last_term and last_term:buf_valid() then
    last_term:close()
  end
  last_term = Snacks.terminal.open(
    ('npx jest --selectProjects %s --coverage=false %s'):format(
      jest_project(vim.fn.expand('%:p')), args),
    { auto_close = false, win = { position = 'bottom', height = 0.4 } }
  )
end

-- Hide any visible terminal; otherwise reopen the last one used. Falls back to
-- a plain shell the first time, before tf/tn have run anything.
local function toggle_terminal()
  for _, term in ipairs(Snacks.terminal.list()) do
    if term:win_valid() and term:valid() then
      last_term = term
      term:hide()
      return
    end
  end
  if last_term and last_term:buf_valid() then
    last_term:show():focus()
  else
    last_term = Snacks.terminal()
  end
end

vim.keymap.set({ 'n', 't' }, '<C-/>', toggle_terminal, { desc = 'Toggle Terminal' })
vim.keymap.set({ 'n', 't' }, '<C-_>', toggle_terminal, { desc = 'Toggle Terminal' })
-- normal mode only: in terminal mode, typing "cd tmp" would hit <leader>tm
vim.keymap.set('n', '<leader>tm', toggle_terminal, { desc = 'Toggle Terminal' })

vim.keymap.set('n', '<leader>tf', function()
  local file = vim.fn.expand('%:p')
  if not file:match('%.test%.[jt]sx?$') and not file:match('%.spec%.[jt]sx?$') then
    vim.notify('Not a test file: ' .. vim.fn.expand('%:t'), vim.log.levels.WARN)
    return
  end
  run_jest(vim.fn.shellescape(file))
end, { desc = 'Run test file (jest)' })

vim.keymap.set('n', '<leader>tn', function()
  local name = vim.fn.input('Test name: ')
  if name == '' then return end
  run_jest(('%s -t %s'):format(
    vim.fn.shellescape(vim.fn.expand('%:p')), vim.fn.shellescape(name)))
end, { desc = 'Run test by name (jest)' })
