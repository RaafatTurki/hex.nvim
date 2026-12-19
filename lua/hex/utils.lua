local M = {}

function M.drop_undo_history()
  local undolevels = vim.o.undolevels
  vim.o.undolevels = -1
  vim.cmd [[exe "normal a \<BS>\<Esc>"]]
  vim.o.undolevels = undolevels
end

function M.dump_to_hex(hex_dump_cmd)
  -- The dump command reads the file directly. Filtering with %! also sends
  -- the buffer to its unused stdin, which can fail with EPIPE on large files.
  if vim.bo.modified then
    vim.b.hex = false
    vim.notify("Save changes before dumping the file to hex", vim.log.levels.WARN)
    return
  end
  local dump = vim.fn.systemlist(hex_dump_cmd .. " " .. vim.fn.shellescape(vim.fn.expand("%:p")))
  if vim.v.shell_error ~= 0 then
    -- BufReadPre may have enabled the hex write hooks already.
    vim.b.hex = false
    vim.notify(table.concat(dump, "\n"), vim.log.levels.ERROR)
    return
  end
  vim.bo.bin = true
  vim.b['hex'] = true
  vim.api.nvim_buf_set_lines(0, 0, -1, false, dump)
  vim.b.hex_ft = vim.bo.ft
  vim.bo.ft = 'xxd'
  M.drop_undo_history()
  M.dettach_all_lsp_clients_from_current_buf()
  vim.bo.mod = false
  vim.bo.fenc = ''
end

function M.assemble_from_hex(hex_assemble_cmd)
  vim.cmd([[%! ]] .. hex_assemble_cmd)
  vim.bo.ft = vim.b.hex_ft
  M.drop_undo_history()
  vim.bo.mod = false
  vim.b['hex'] = false
end

function M.begin_patch_from_hex(hex_assemble_cmd)
  vim.b.hex_cur_pos = vim.fn.getcurpos()
  vim.cmd([[%! ]] .. hex_assemble_cmd)
end

function M.finish_patch_from_hex(hex_dump_cmd)
  vim.cmd([[%! ]] .. hex_dump_cmd)
  vim.fn.setpos('.', vim.b.hex_cur_pos)
  vim.bo.mod = true
end

function M.is_program_executable(program)
  if vim.fn.executable(program) == 1 then
    return true
  else
    vim.notify(program .. " is not installed on this system, aborting!", vim.log.levels.WARN)
    return false
  end
end

function M.dettach_all_lsp_clients_from_current_buf()
  local attached_servers = vim.lsp.get_clients({ bufnr = vim.api.nvim_get_current_buf() })
  for _, attached_server in ipairs(attached_servers) do
    attached_server.stop()
  end
end

return M
