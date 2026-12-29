"""Runs fireworks.pl in a real pseudo-terminal, replays its output on a tiny screen
model, and checks what is left on screen. Used by the GitHub Actions workflow."""
import fcntl, os, pty, re, select, signal, struct, subprocess, sys, termios, time
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', 'fireworks.pl')
TOKEN = re.compile(r'\x1b\[([?\d;]*)([A-Za-z])|([^\x1b])', re.S)

class Screen:
    def __init__(s, w, h, lines):
        s.w, s.h, s.x, s.scroll = w, h, 0, []
        s.g = [list(l.ljust(w)) for l in lines] + [[' '] * w for _ in range(h - len(lines))]
        s.y, s.bad, s.hidden = len(lines), [], False
    def feed(s, text):
        for m in TOKEN.finditer(text):
            arg, cmd, ch = m.groups()
            if cmd == 'H':
                y, x = (int(v) for v in arg.split(';')); s.y, s.x = y - 1, x - 1
                if not (0 <= s.y < s.h and 0 <= s.x < s.w): s.bad.append((s.y, s.x)); s.y = s.x = 0
            elif cmd == 'J':
                for y in range(s.y, s.h): s.g[y] = [' '] * s.w
            elif cmd in ('h', 'l'): s.hidden = cmd == 'l'
            elif ch == '\n':
                s.x = 0   # the tty turns \n into \r\n
                if s.y == s.h - 1: s.scroll.append(s.g.pop(0)); s.g.append([' '] * s.w)
                else: s.y += 1
            elif ch and ch != '\r':
                if s.x < s.w: s.g[s.y][s.x] = ch
                s.x += 1
    def rows(s): return [''.join(r).rstrip() for r in s.g]

def run(name, w, h, used, args, answer=True, key_at=None, sig_at=None, expect_greeting=True, piped=False):
    old = [f'existing line {i}' for i in range(used)]
    scr = Screen(w, h, old)
    pid, fd = pty.fork()
    if pid == 0:
        time.sleep(0.3)                    # let the parent set the size
        os.environ['TERM'] = 'xterm-256color'
        if piped: os.execvp('sh', ['sh', '-c', 'cat "$0" | perl - "$@"', SCRIPT] + args)
        os.execvp('perl', ['perl', SCRIPT] + args)
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack('HHHH', h, w, 0, 0))
    before = termios.tcgetattr(fd)
    start, raw, seen, frames = time.time(), b'', set(), 0
    after = None
    while True:
        now = time.time() - start
        if now > 30: os.kill(pid, signal.SIGKILL); raise SystemExit(f'{name}: hung')
        if key_at and now > key_at: os.write(fd, b'q'); key_at = None
        if sig_at and now > sig_at: os.write(fd, b'\x03'); sig_at = None
        if select.select([fd], [], [], 0.05)[0]:
            try: data = os.read(fd, 65536)
            except OSError: break
            if not data: break
            raw += data
            if b'\x1b[6n' in data and answer: os.write(fd, f'\x1b[{scr.y + 1};1R'.encode())
            cut = max(raw.rfind(b'\x1b'), 0) if not raw.endswith(b'\n') else len(raw)
            text = raw[:cut].decode('utf-8'); raw = raw[cut:]
            scr.feed(text); frames += 1
            seen.update(re.findall(r'[@*+|]', text))
            if '?25h' in text: after = 'restored'
    scr.feed(raw.decode('utf-8'))
    took = time.time() - start
    _, status = os.waitpid(pid, 0)
    rows = scr.rows()
    blocks = sum(r.count('\u2588') for r in rows)
    junk = [r for r in rows if re.search(r'[@*+|:.]', r)]
    kept = [r for r in [''.join(l).rstrip() for l in scr.scroll] + rows if r.startswith('existing')]
    problems = []
    if status: problems.append(f'exit status {status}')
    if scr.bad: problems.append(f'drew outside the screen {scr.bad[:3]}')
    if junk: problems.append(f'sparks left behind {junk[:2]}')
    if answer and kept != old: problems.append(f'existing text damaged: {len(kept)}/{len(old)}')
    if scr.hidden: problems.append('cursor still hidden')
    if expect_greeting and not (blocks or any('H' in r and 'Y' in r for r in rows)): problems.append('no greeting')
    if not expect_greeting and blocks: problems.append('countdown digits left behind')
    if expect_greeting and not {'@', '*', '|'} <= seen: problems.append(f'no fireworks seen {seen}')
    return name, took, frames, problems, rows

CASES = [
    dict(name='piped into perl, not installed', w=80, h=24, used=5, args=['-Countdown', '1', '-Seconds', '7'], piped=True),
    dict(name='mac default 80x24', w=80, h=24, used=5, args=['-Countdown', '2', '-Seconds', '7']),
    dict(name='full screen of text', w=80, h=24, used=23, args=['-Countdown', '1', '-Seconds', '7']),
    dict(name='large 200x55', w=200, h=55, used=12, args=['-Countdown', '1', '-Seconds', '7']),
    dict(name='tiny 30x8', w=30, h=8, used=3, args=['-Countdown', '1', '-Seconds', '7']),
    dict(name='no cursor reply', w=80, h=30, used=4, args=['-Countdown', '1', '-Seconds', '7'], answer=False),
    dict(name='key stops countdown', w=80, h=24, used=5, args=[], key_at=2.5, expect_greeting=False),
    *[dict(name=f'ctrl+c stops at {t}s', w=80, h=24, used=5, args=['-Countdown', '0', '-Seconds', '20'], sig_at=t) for t in (5, 5.5, 6, 6.5)],
]
def run_case(case): return run(**case)

if __name__ == "__main__":
    failed = False
    with ProcessPoolExecutor(len(CASES)) as pool:
        for name, took, frames, problems, rows in pool.map(run_case, CASES):
            failed |= bool(problems)
            print(f"{'FAIL' if problems else 'ok  '} {name}: {took:.1f}s, {frames} reads {problems or ''}")
            if problems or name.startswith("mac"): print("\n".join("    |" + r for r in rows))
    sys.exit(failed)
