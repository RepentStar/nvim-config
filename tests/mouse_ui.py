"""Run: python tests/mouse_ui.py (requires msgpack).

Middle-click positions the cursor without pasting; middle-drag on buffer text
creates a blockwise selection that survives button release (including reverse
and consecutive drags), while middle-drag on window borders/statuslines resizes
windows without entering visual mode.
"""
import msgpack
import os
import pathlib
import queue
import subprocess
import threading
import time


class Child:
    def __init__(self, keymaps):
        self.process = subprocess.Popen(
            ['nvim', '--embed', '-u', 'NONE', '-i', 'NONE', '-n'],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        )
        self.responses = queue.Queue()
        self.index = 0

        def read():
            unpacker = msgpack.Unpacker(raw=False)
            while True:
                data = os.read(self.process.stdout.fileno(), 65536)
                if not data:
                    break
                unpacker.feed(data)
                for item in unpacker:
                    if item[0] == 1:
                        self.responses.put(item)

        threading.Thread(target=read, daemon=True).start()
        self.request('nvim_ui_attach', 80, 24, {'rgb': True, 'ext_linegrid': True})
        self.lua(
            'package.loaded["which-key"] = { add = function() end }; '
            'vim.o.mouse = "a"; vim.o.number = false; vim.o.relativenumber = false; '
            'vim.o.laststatus = 0; vim.o.showtabline = 0; '
            'dofile(' + string_literal(keymaps) + '); '
            'vim.fn.setreg(\'"\', "PASTE_ME"); '
            'vim.api.nvim_buf_set_lines(0, 0, -1, false, { "abcdefgh", "12345678", "ABCDEFGH", "ijklmnop" }); '
            'vim.cmd("redraw")'
        )

    def request(self, method, *args):
        self.index += 1
        self.process.stdin.write(msgpack.packb([0, self.index, method, list(args)], use_bin_type=True))
        self.process.stdin.flush()
        item = self.responses.get(timeout=15)
        assert item[1] == self.index and not item[2], item
        return item[3]

    def lua(self, code):
        return self.request('nvim_exec_lua', code, [])

    def mouse(self, action, row, col):
        self.request('nvim_input_mouse', 'middle', action, '', 0, row, col)
        time.sleep(0.05)

    def close(self):
        if self.process.poll() is None:
            self.process.kill()
        self.process.wait(timeout=10)


def string_literal(value):
    return '"' + value.replace('\\', '\\\\').replace('"', '\\"') + '"'


if __name__ == '__main__':
    keymaps = (pathlib.Path(__file__).resolve().parents[1] / 'lua' / 'custom' / 'keymaps.lua').as_posix()
    child = Child(keymaps)
    try:
        # Plain middle click moves the cursor without pasting or touching registers.
        child.mouse('press', 2, 3)
        child.mouse('release', 2, 3)
        assert child.lua('return vim.api.nvim_get_mode().mode') == 'n', 'Plain middle click must stay in normal mode'
        assert child.lua('return vim.api.nvim_win_get_cursor(0)') == [3, 3], 'Plain middle click must move cursor'
        assert child.lua('return vim.fn.getreg(\'"\')') == 'PASTE_ME', 'Plain middle click must not overwrite unnamed register'
        assert child.lua('return vim.api.nvim_buf_get_lines(0, 0, 1, false)[1]') == 'abcdefgh', 'Plain middle click must not paste'

        # Forward middle-drag performs blockwise selection.
        child.mouse('press', 1, 2)
        child.mouse('drag', 2, 4)
        child.mouse('drag', 3, 5)
        child.mouse('release', 3, 5)
        assert child.lua('return vim.api.nvim_get_mode().mode') == '\x16', 'Middle drag must leave blockwise visual mode active'
        assert child.lua('vim.cmd("normal! y"); return { vim.fn.getreg(\'"\'), vim.fn.getregtype(\'"\') }') == [
            '3456\nCDEF\nklmn', '\x164',
        ]

        # Reverse middle-drag performs blockwise selection.
        child.mouse('press', 3, 6)
        child.mouse('drag', 1, 2)
        child.mouse('release', 1, 2)
        assert child.lua('vim.cmd("normal! y"); return { vim.fn.getreg(\'"\'), vim.fn.getregtype(\'"\') }') == [
            '34567\nCDEFG\nklmno', '\x165',
        ]

        # Consecutive middle-click then immediate middle-drag on the same cell
        # (triggers <2-MiddleMouse>/<2-MiddleDrag>/<2-MiddleRelease>).
        child.mouse('press', 1, 2)
        child.mouse('release', 1, 2)
        child.mouse('press', 1, 2)
        child.mouse('drag', 2, 4)
        child.mouse('release', 2, 4)
        assert child.lua('return vim.api.nvim_get_mode().mode') == '\x16', 'Consecutive same-cell middle drag must enter block visual'
        assert child.lua('vim.cmd("normal! y"); return { vim.fn.getreg(\'"\'), vim.fn.getregtype(\'"\') }') == [
            '345\nCDE', '\x163',
        ]

        # From characterwise visual mode: plain middle click exits visual; middle drag switches to blockwise selection.
        child.lua('vim.api.nvim_win_set_cursor(0, { 1, 0 })')
        child.request('nvim_input', 'vll')
        time.sleep(0.05)
        child.mouse('press', 2, 3)
        child.mouse('release', 2, 3)
        assert child.lua('return vim.api.nvim_get_mode().mode') == 'n', 'Plain middle click in visual mode must return to normal mode'
        assert child.lua('return vim.api.nvim_win_get_cursor(0)') == [3, 3]

        child.lua('vim.api.nvim_win_set_cursor(0, { 1, 0 })')
        child.request('nvim_input', 'vll')
        time.sleep(0.05)
        child.mouse('press', 1, 2)
        child.mouse('drag', 2, 4)
        child.mouse('release', 2, 4)
        assert child.lua('return vim.api.nvim_get_mode().mode') == '\x16', 'Middle drag from visual mode must switch to block visual'
        assert child.lua('vim.cmd("normal! y"); return { vim.fn.getreg(\'"\'), vim.fn.getregtype(\'"\') }') == [
            '345\nCDE', '\x163',
        ]

        # Middle-drag on statusline and vertical split separator resizes windows without entering visual mode.
        child.lua('vim.o.laststatus = 2; vim.cmd("split"); vim.cmd("redraw")')
        win_h = child.lua('return vim.api.nvim_win_get_height(0)')
        child.mouse('press', win_h, 5)
        child.mouse('drag', win_h + 2, 5)
        child.mouse('release', win_h + 2, 5)
        assert child.lua('return vim.api.nvim_get_mode().mode') == 'n', 'Statusline middle drag must stay in normal mode'
        assert child.lua('return vim.api.nvim_win_get_height(0)') == win_h + 2, 'Statusline middle drag must resize window height'

        child.lua('vim.cmd("only"); vim.cmd("vsplit"); vim.cmd("wincmd h"); vim.cmd("redraw")')
        win_w = child.lua('return vim.api.nvim_win_get_width(0)')
        child.mouse('press', 2, win_w)
        child.mouse('drag', 2, win_w + 5)
        child.mouse('release', 2, win_w + 5)
        assert child.lua('return vim.api.nvim_get_mode().mode') == 'n', 'Vertical border middle drag must stay in normal mode'
        assert child.lua('return vim.api.nvim_win_get_width(0)') == win_w + 5, 'Vertical border middle drag must resize window width'

        # With clipboard=unnamedplus, middle click and drag must not paste or overwrite system clipboards.
        child.lua(
            'vim.cmd("only"); vim.o.laststatus = 0; '
            'local clip = { ["+"] = { { "CLIP" }, "c" }, ["*"] = { { "PRIM" }, "c" } }; '
            'vim.g.clipboard = { name = "test", '
            'copy = { ["+"] = function(l, t) clip["+"] = { l, t } end, ["*"] = function(l, t) clip["*"] = { l, t } end }, '
            'paste = { ["+"] = function() return clip["+"] end, ["*"] = function() return clip["*"] end } }; '
            'vim.o.clipboard = "unnamedplus"; '
            'vim.api.nvim_buf_set_lines(0, 0, -1, false, { "abcdefgh", "12345678", "ABCDEFGH", "ijklmnop" }); '
            'vim.cmd("redraw")'
        )
        child.mouse('press', 0, 1)
        child.mouse('release', 0, 1)
        assert child.lua('return vim.api.nvim_buf_get_lines(0, 0, -1, false)') == ['abcdefgh', '12345678', 'ABCDEFGH', 'ijklmnop']
        assert child.lua('return { vim.fn.getreg("+"), vim.fn.getreg("*") }') == ['CLIP', 'PRIM']

        child.mouse('press', 0, 1)
        child.mouse('drag', 1, 3)
        child.mouse('release', 1, 3)
        assert child.lua('return vim.api.nvim_get_mode().mode') == '\x16'
        assert child.lua('return vim.api.nvim_buf_get_lines(0, 0, -1, false)') == ['abcdefgh', '12345678', 'ABCDEFGH', 'ijklmnop']
        assert child.lua('return { vim.fn.getreg("+"), vim.fn.getreg("*") }') == ['CLIP', 'PRIM']
    finally:
        child.close()

    print('middle-mouse block selection UI tests passed')
