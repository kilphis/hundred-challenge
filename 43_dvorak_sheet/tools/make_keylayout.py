"""Programmer Dvorak - QWERTY CMD の .keylayout を作る。
素・⇧・option は Programmer Dvorak、⌘ を押している間だけ QWERTY、control は Dvorak の字の制御文字。
配列は Sources/DvorakSheet/Layout.swift と同じ(keyCode → 素の字・⇧ の字)。
使い方: uv run --no-project tools/make_keylayout.py [出力先]
"""
import sys
from pathlib import Path

def rows(pairs, codes):
    return {c: (p[0], p[-1]) for p, c in zip(pairs.split(" "), codes)}

PD = {}
PD |= rows("$~ &% [7 {5 }3 (1 =9 *0 )2 +4 ]6 !8 #`", [50, 18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24])
PD |= rows(";: ,< .> pP yY fF gG cC rR lL /? @^ \\|", [12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33, 30, 42])
PD |= rows("aA oO eE uU iI dD hH tT nN sS -_", [0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39])
PD |= rows("'\" qQ jJ kK xX bB mM wW vV zZ", [6, 7, 8, 9, 11, 45, 46, 43, 47, 44])
PD[10] = PD[50]  # ISO の左上キー

QW = {}
QW |= rows("`~ 1! 2@ 3# 4$ 5% 6^ 7& 8* 9( 0) -_ =+", [50, 18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24])
QW |= rows("qQ wW eE rR tT yY uU iI oO pP [{ ]} \\|", [12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33, 30, 42])
QW |= rows("aA sS dD fF gG hH jJ kK lL ;: '\"", [0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39])
QW |= rows("zZ xX cC vV bB nN mM ,< .> /?", [6, 7, 8, 9, 11, 45, 46, 43, 47, 44])
QW[10] = QW[50]

# 文字以外のキー(どの層でも同じ)
SPECIAL = {36: "\r", 48: "\t", 49: " ", 51: "\x08", 53: "\x1b", 76: "\x03", 117: "\x7f",
           123: "\x1c", 124: "\x1d", 125: "\x1f", 126: "\x1e", 115: "\x01", 119: "\x04",
           116: "\x0b", 121: "\x0c", 114: "\x05", 71: "\x1b",
           65: ".", 67: "*", 69: "+", 75: "/", 78: "-", 81: "=", 82: "0", 83: "1", 84: "2",
           85: "3", 86: "4", 87: "5", 88: "6", 89: "7", 91: "8", 92: "9"}
for c in [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90]:
    SPECIAL[c] = "\x10"  # F1〜F20

def ctrl(ch):
    if ch.isalpha():
        return chr(ord(ch.lower()) - 96)
    return {"[": "\x1b", "\\": "\x1c", "]": "\x1d", "-": "\x1f"}.get(ch, ch)

LAYERS = [  # (index, 修飾キー, keyCode → 字)
    (0, "", lambda c: PD[c][0]),
    (1, "anyShift caps?", lambda c: PD[c][1]),
    (2, "caps", lambda c: PD[c][1] if PD[c][0].isalpha() else PD[c][0]),
    (3, "anyOption caps?", lambda c: PD[c][0]),
    (4, "anyOption anyShift caps?", lambda c: PD[c][1]),
    (5, "command caps? anyOption? anyControl?", lambda c: QW[c][0]),
    (6, "command anyShift caps? anyOption? anyControl?", lambda c: QW[c][1]),
    (7, "anyControl anyShift? caps? anyOption?", lambda c: ctrl(PD[c][0])),
]

def esc(s):
    return "".join(ch if ch.isalnum() else f"&#x{ord(ch):04X};" for ch in s)

out = ['<?xml version="1.1" encoding="UTF-8"?>',
       '<!DOCTYPE keyboard SYSTEM "file://localhost/System/Library/DTDs/KeyboardLayout.dtd">',
       '<keyboard group="126" id="-23471" name="Programmer Dvorak - QWERTY CMD" maxout="1">',
       '  <layouts><layout first="0" last="255" mapSet="ANSI" modifiers="mods"/></layouts>',
       '  <modifierMap id="mods" defaultIndex="0">']
for i, keys, _ in LAYERS:
    out.append(f'    <keyMapSelect mapIndex="{i}"><modifier keys="{keys}"/></keyMapSelect>')
out += ['  </modifierMap>', '  <keyMapSet id="ANSI">']
for i, _, f in LAYERS:
    out.append(f'    <keyMap index="{i}">')
    for c in sorted(set(PD) | set(SPECIAL)):
        ch = SPECIAL.get(c) or f(c)
        out.append(f'      <key code="{c}" output="{esc(ch)}"/>')
    out.append('    </keyMap>')
out += ['  </keyMapSet>', '</keyboard>', '']

dest = Path(sys.argv[1] if len(sys.argv) > 1 else
            Path.home() / "Library/Keyboard Layouts/Programmer Dvorak - QWERTY CMD.keylayout")
dest.parent.mkdir(parents=True, exist_ok=True)
dest.write_text("\n".join(out), encoding="utf-8")
print(dest)
