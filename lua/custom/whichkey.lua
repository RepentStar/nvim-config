require('which-key').setup({
  delay = 300,
  triggers = {
    { '<auto>', mode = 'nxso' },
    { 's', mode = { 'n', 'x' } },
  },
})

require('which-key').add({
  { 's', group = 'surround', mode = { 'n', 'x' } },
  { 'sa', desc = 'Add surrounding', mode = { 'n', 'x' } },
  { 'sd', desc = 'Delete surrounding' },
  { 'sr', desc = 'Replace surrounding' },
  { 'sf', desc = 'Find right' },
  { 'sF', desc = 'Find left' },
  { 'sh', desc = 'Highlight' },
  { 'sn', desc = 'Update n_lines' },
})
