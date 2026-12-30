"""Copy shared_src/boss.lua into LarpLite and bgsiscript (between the boss markers)."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BEGIN = '-- BEGIN shared boss (generated from shared_src/boss.lua by tools/port_boss.py)\n'
END = '-- END shared boss\n'


def generate():
    boss = (ROOT / 'shared_src/boss.lua').read_text(encoding='utf-8').replace('\r\n', '\n')
    for name in ('src/larplite.lua', 'bgsiscript'):
        path = ROOT / name
        raw = path.read_bytes()
        crlf = b'\r\n' in raw
        text = raw.decode('utf-8').replace('\r\n', '\n')
        head, rest = text.split(BEGIN, 1)
        tail = rest.split(END, 1)[1]
        new = head + BEGIN + boss + END + tail
        if crlf:
            new = new.replace('\n', '\r\n')
        if new.encode('utf-8') != raw:
            path.write_bytes(new.encode('utf-8'))


if __name__ == '__main__':
    generate()
