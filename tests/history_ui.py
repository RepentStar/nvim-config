"""Run: python tests/history_ui.py (requires msgpack and the installed plugins).

Attach an actual UI: headless startup misses the command-line file regression.
All edited files, views and ShaDa records are isolated in a temporary directory.
"""
import json
import os
import pathlib
import queue
import subprocess
import tempfile
import threading
import time

import msgpack


class Child:
    def __init__(self, init, root, path, extra=()):
        self.process = subprocess.Popen(
            ['nvim', '--embed', '-u', str(init), '-i', str(root / 'history.shada'), '-n', *extra, str(path)],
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

    def request(self, method, *args):
        self.index += 1
        self.process.stdin.write(msgpack.packb([0, self.index, method, list(args)], use_bin_type=True))
        self.process.stdin.flush()
        item = self.responses.get(timeout=15)
        assert item[1] == self.index, 'unexpected RPC response'
        assert not item[2], item[2]
        return item[3]

    def lua(self, code):
        return self.request('nvim_exec_lua', code, [])

    def close(self):
        if self.process.poll() is None:
            self.process.kill()
        self.process.wait(timeout=10)


with tempfile.TemporaryDirectory(prefix='nvim-history-') as directory:
    root = pathlib.Path(directory)
    config = pathlib.Path(__file__).resolve().parents[1].as_posix()
    path = root / 'file.md'
    path.write_text('\n'.join(f'### Section {i}\n\n正文 content {i}\n' for i in range(30)), encoding='utf-8')
    init = root / 'init.lua'
    init.write_text(
        'vim.opt.rtp:prepend(' + json.dumps(config) + ')\n'
        'vim.opt.viewdir = ' + json.dumps((root / 'view').as_posix()) + '\n'
        'vim.g.custom_view_allow_temp = true\n'
        'dofile(' + json.dumps(config + '/init.lua') + ')\n', encoding='utf-8',
    )
    expected = 1
    for command, row in [('q', 20), ('qa', 31), ('wq', 42), ('qa', 42)]:
        child = Child(init, root, path)
        try:
            child.request('nvim_ui_attach', 100, 35, {'rgb': True, 'ext_linegrid': True})
            time.sleep(0.3)
            assert child.lua('return vim.v.vim_did_enter') == 1, 'startup did not finish'
            messages = child.lua('return vim.fn.execute("messages")')
            assert 'E5113' not in messages and 'Error in ' not in messages, messages
            cursor = child.lua('return vim.api.nvim_win_get_cursor(0)')
            assert cursor[0] == expected, f'reopen after previous quit: expected {expected}, got {cursor}'
            child.request('nvim_input', f'{row}G')
            time.sleep(0.1)
            assert child.lua('return vim.api.nvim_win_get_cursor(0)[1]') == row
            child.request('nvim_input', f':{command}\r')
            assert child.process.wait(timeout=10) == 0
            expected = row
        finally:
            child.close()

    # An explicit command-line location must take precedence over history.
    child = Child(init, root, path, ['+5'])
    try:
        child.request('nvim_ui_attach', 100, 35, {'rgb': True, 'ext_linegrid': True})
        time.sleep(0.3)
        assert child.lua('return vim.api.nvim_win_get_cursor(0)[1]') == 5
        child.request('nvim_input', ':qa\r')
        assert child.process.wait(timeout=10) == 0
    finally:
        child.close()

print('history UI tests passed (:q, :qa, :wq, explicit +line)')
