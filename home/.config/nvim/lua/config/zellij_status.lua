local M = {}

function M.setup()
  if not vim.env.ZELLIJ_SESSION_NAME or not vim.env.ZELLIJ_PANE_ID or vim.fn.executable("dev") ~= 1 then
    return
  end

  vim.system(
    { "dev", "--editor-context" },
    { text = true },
    vim.schedule_wrap(function(context)
      if context.code ~= 0 then
        return
      end
      local session, root = context.stdout:match("^([^\n]+)\n([^\n]+)\n$")
      if not session then
        return
      end

      local group = vim.api.nvim_create_augroup("ProjectEditorStatus", { clear = true })
      local pending, sending, last_sent
      local function send(text, callback)
        return vim.system({
          "zellij",
          "--session",
          session,
          "pipe",
          "--",
          "zjstatus::pipe::pipe_editor_status::" .. text,
        }, { timeout = 800 }, callback)
      end

      local function flush()
        if sending or pending == nil then
          return
        end
        local text = pending
        pending = nil
        if text == last_sent then
          return
        end

        sending = send(
          text,
          vim.schedule_wrap(function(result)
            sending = nil
            last_sent = result.code == 0 and text or nil
            flush()
          end)
        )
      end

      local function update(event)
        if event and event.event == "FocusGained" then
          last_sent = nil
        end
        if vim.api.nvim_win_get_config(0).relative ~= "" then
          return
        end

        local name = vim.api.nvim_buf_get_name(0)
        local text = ""
        if vim.bo.buftype == "" and name ~= "" then
          local path = (vim.fs.relpath(root, name) or vim.fn.fnamemodify(name, ":~"))
            :gsub("%c", "?")
            :gsub("::", "∶∶")
          local marker = vim.bo.modified and " ●" or ""
          local width = vim.o.columns + 1 - vim.fn.strdisplaywidth(marker)
          if vim.fn.strdisplaywidth(path) > width then
            local tail = vim.fn.strchars(path)
            repeat
              path = vim.fn.strcharpart(path, 1)
              tail = tail - 1
            until tail == 0 or vim.fn.strdisplaywidth(path) < width
            path = "…" .. path
          end
          text = path .. marker
        end
        pending = text
        flush()
      end

      vim.api.nvim_create_autocmd({
        "BufEnter",
        "BufFilePost",
        "BufModifiedSet",
        "FocusGained",
        "VimResized",
        "WinEnter",
      }, { group = group, callback = update })
      vim.api.nvim_create_autocmd("VimLeavePre", {
        group = group,
        callback = function()
          if sending then
            sending:wait(200)
          end
          send(""):wait(200)
        end,
      })
      update()
    end)
  )
end

return M
