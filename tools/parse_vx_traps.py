import struct
import zlib
import glob
import os
import re

BASE = r"C:\Users\화평\.gemini\antigravity\brain\404800d7-922f-4fad-ae22-fadc9c09535a\scratch\rgss2a_unpacked\Data"

class RubyObj:
    def __init__(self, cls, ivars=None):
        self.cls = cls
        self.ivars = ivars or {}
    def __repr__(self):
        return f"<{self.cls} {list(self.ivars.keys())}>"

class MarshalReader:
    def __init__(self, data):
        self.data = data
        self.pos = 0
        self.symbols = []
        self.objects = []
        ver = self.read_bytes(2)
        if ver != b'\x04\x08':
            raise ValueError(f"Unsupported Marshal version: {ver}")

    def read_bytes(self, n):
        b = self.data[self.pos:self.pos+n]
        self.pos += n
        return b

    def read_u8(self):
        b = self.data[self.pos]
        self.pos += 1
        return b

    def read_fixnum(self):
        c = struct.unpack('b', self.read_bytes(1))[0]
        if c == 0:
            return 0
        if 5 <= c <= 127:
            return c - 5
        if -128 <= c <= -6:
            return c + 5
        if 1 <= c <= 4:
            val = int.from_bytes(self.read_bytes(c), 'little', signed=False)
            return val
        if -4 <= c <= -1:
            n = -c
            raw = self.read_bytes(n) + b'\xff' * (4 - n)
            return struct.unpack('<i', raw)[0]
        raise ValueError(f"Bad fixnum prefix: {c}")

    def read_symbol(self):
        n = self.read_fixnum()
        s = self.read_bytes(n).decode('utf-8', errors='replace')
        self.symbols.append(s)
        return s

    def read_sym_or_link(self):
        t = chr(self.read_u8())
        if t == ':':
            return self.read_symbol()
        if t == ';':
            idx = self.read_fixnum()
            return self.symbols[idx]
        raise ValueError(f"Expected symbol, got {t!r} at {self.pos}")

    def read(self):
        t = chr(self.read_u8())
        if t == '0':
            return None
        if t == 'T':
            return True
        if t == 'F':
            return False
        if t == 'i':
            return self.read_fixnum()
        if t == ':':
            return self.read_symbol()
        if t == ';':
            return self.symbols[self.read_fixnum()]
        if t == '@':
            return self.objects[self.read_fixnum()]
        if t == 'f':
            n = self.read_fixnum()
            s = self.read_bytes(n).decode('ascii', errors='replace')
            val = float(s.split('\x00')[0])
            self.objects.append(val)
            return val
        if t == '"':
            n = self.read_fixnum()
            raw = self.read_bytes(n)
            self.objects.append(raw)
            return raw
        if t == '[':
            n = self.read_fixnum()
            arr = []
            self.objects.append(arr)
            for _ in range(n):
                arr.append(self.read())
            return arr
        if t == '{':
            n = self.read_fixnum()
            d = {}
            self.objects.append(d)
            for _ in range(n):
                k = self.read()
                v = self.read()
                d[k] = v
            return d
        if t == 'o':
            cls = self.read_sym_or_link()
            obj = RubyObj(cls)
            self.objects.append(obj)
            n = self.read_fixnum()
            for _ in range(n):
                k = self.read_sym_or_link()
                v = self.read()
                obj.ivars[k.lstrip('@')] = v
            return obj
        if t == 'u':
            cls = self.read_sym_or_link()
            n = self.read_fixnum()
            raw = self.read_bytes(n)
            obj = RubyObj(cls, {'_raw': raw})
            self.objects.append(obj)
            return obj
        if t == 'I':
            inner = self.read()
            n = self.read_fixnum()
            ivars = {}
            for _ in range(n):
                k = self.read_sym_or_link()
                v = self.read()
                ivars[k] = v
            if isinstance(inner, bytes):
                try:
                    return inner.decode('utf-8')
                except:
                    return inner.decode('cp949', errors='replace')
            return inner
        raise ValueError(f"Unknown Marshal tag {t!r} at pos {self.pos}")

def load_rvdata(path):
    with open(path, 'rb') as f:
        return MarshalReader(f.read()).read()

def decode_str(v):
    if isinstance(v, bytes):
        try: return v.decode('utf-8')
        except: return v.decode('cp949', errors='replace')
    return str(v) if v is not None else ""

# 1. Load MapInfos
map_infos = load_rvdata(os.path.join(BASE, "MapInfos.rvdata"))
map_names = {}
for mid, info in map_infos.items():
    map_names[mid] = decode_str(info.ivars.get('name', ''))

print("=== MAPS ===")
for mid in sorted(map_names):
    print(f"Map{mid:03d}: {map_names[mid]}")

# 2. Scan all Maps for trap-like events
TRIGGER_NAMES = {0: "결정키", 1: "플레이어접촉", 2: "이벤트접촉", 3: "자동실행", 4: "병렬처리"}
CMD_NAMES = {
    101: "텍스트표시",
    102: "선택지",
    111: "조건분기",
    117: "커먼이벤트",
    121: "스위치조작",
    122: "변수조작",
    123: "셀프스위치",
    201: "장소이동",
    205: "이동루트",
    225: "화면셰이크",
    230: "대기",
    250: "SE재생",
    311: "HP증감",
    313: "스테이트변경",
    353: "게임오버",
    354: "타이틀로",
    355: "스크립트",
}

print("\n=== TRAP / HAZARD / GAMEOVER EVENTS BY MAP ===")
for mpath in sorted(glob.glob(os.path.join(BASE, "Map[0-9][0-9][0-9].rvdata"))):
    mid = int(os.path.basename(mpath)[3:6])
    m = load_rvdata(mpath)
    events = m.ivars.get('events', {})
    findings = []
    for eid in sorted(events):
        ev = events[eid]
        ename = decode_str(ev.ivars.get('name', ''))
        ex, ey = ev.ivars.get('x'), ev.ivars.get('y')
        for pidx, page in enumerate(ev.ivars.get('pages', []), 1):
            trig = page.ivars.get('trigger', 0)
            cmds = page.ivars.get('list', [])
            codes = [c.ivars.get('code') for c in cmds]
            texts = []
            has_gameover = 353 in codes
            has_hp = 311 in codes
            has_state = 313 in codes
            has_common = [c.ivars.get('parameters', [None])[0] for c in cmds if c.ivars.get('code') == 117]
            has_script = [decode_str(c.ivars.get('parameters', [''])[0]) for c in cmds if c.ivars.get('code') in (355, 655)]
            for c in cmds:
                if c.ivars.get('code') == 401:
                    texts.append(decode_str(c.ivars.get('parameters', [''])[0]))
            joined_txt = " / ".join(texts)
            is_trap_name = any(k in ename for k in ["함정", "트랩", "가시", "죽", "사망", "경비", "적", "괴물", "귀신", "폭탄", "독", "레이저", "감시", "불", "구멍", "EV"])
            is_trap_cmd = has_gameover or has_hp or has_state or (trig in (1, 2, 4) and (has_common or any(k in joined_txt for k in ["죽", "사망", "함정", "트랩", "걸렸", "발각", "추락", "감전", "폭발", "피"])))
            if has_gameover or has_hp or has_state or (trig in (1, 2) and is_trap_name) or any(k in joined_txt for k in ["함정", "트랩", "게임오버", "사망", "즉사"]):
                findings.append(f"  EV{eid:03d} '{ename}' ({ex},{ey}) P{pidx}[{TRIGGER_NAMES.get(trig,trig)}]: "
                                f"GO={has_gameover} HP={has_hp} State={has_state} CE={has_common} "
                                f"Script={has_script[:2]} Text={joined_txt[:120]}")
    if findings:
        print(f"\n[Map{mid:03d}] {map_names.get(mid, '')}")
        for f in findings:
            print(f)

# 3. CommonEvents
print("\n=== COMMON EVENTS ===")
ces = load_rvdata(os.path.join(BASE, "CommonEvents.rvdata"))
for ce in ces:
    if ce is None: continue
    cid = ce.ivars.get('id')
    cname = decode_str(ce.ivars.get('name', ''))
    trig = ce.ivars.get('trigger', 0)
    cmds = ce.ivars.get('list', [])
    codes = [c.ivars.get('code') for c in cmds]
    if len(cmds) > 1 or cname:
        texts = [decode_str(c.ivars.get('parameters', [''])[0]) for c in cmds if c.ivars.get('code') == 401]
        print(f"CE{cid:03d} '{cname}' trig={trig} cmds={len(cmds)} GO={353 in codes} HP={311 in codes} Text={' / '.join(texts)[:100]}")
