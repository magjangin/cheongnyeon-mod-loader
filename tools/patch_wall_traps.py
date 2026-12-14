import struct, os, shutil
from parse_vx_traps import MarshalReader, decode_str, BASE

class OffsetMarshalReader(MarshalReader):
    def read(self):
        start = self.pos
        val = super().read()
        end = self.pos
        if hasattr(val, 'ivars'):
            val._span = (start, end)
        return val

    def read_int_with_span(self):
        pass

def patch_map_wall_traps(map_id):
    path = os.path.join(BASE, f"Map{map_id:03d}.rvdata")
    raw = bytearray(open(path, 'rb').read())
    # We'll locate exact byte offsets of @trigger and @code by recording positions during parse
    class TrackReader(MarshalReader):
        def read(self):
            t = chr(self.data[self.pos])
            if t == 'o':
                self.pos += 1
                cls = self.read_sym_or_link()
                from parse_vx_traps import RubyObj
                obj = RubyObj(cls)
                self.objects.append(obj)
                n = self.read_fixnum()
                obj._ivar_spans = {}
                for _ in range(n):
                    k = self.read_sym_or_link()
                    v_start = self.pos
                    v = self.read()
                    v_end = self.pos
                    obj.ivars[k.lstrip('@')] = v
                    obj._ivar_spans[k.lstrip('@')] = (v_start, v_end)
                return obj
            return super().read()

    m = TrackReader(bytes(raw)).read()
    patched_events = 0
    patched_pages = 0
    for eid, ev in sorted(m.ivars['events'].items()):
        ename = decode_str(ev.ivars.get('name', ''))
        if '벽' not in ename:
            continue
        ev_patched = False
        for pidx, page in enumerate(ev.ivars.get('pages', []), 1):
            cmds = page.ivars.get('list', [])
            has_go_pic = any(
                c.ivars.get('code') == 231 and len(c.ivars.get('parameters', [])) > 1
                and 'gameover' in decode_str(c.ivars['parameters'][1]).lower()
                for c in cmds
            )
            if not has_go_pic:
                continue
            # Patch trigger -> 0 (Action Button, 1 byte: 'i\x00')
            ts, te = page._ivar_spans['trigger']
            assert raw[ts] == ord('i') and (te - ts) == 2, f"Unexpected trigger span {raw[ts:te]}"
            raw[ts+1] = 0x00
            # Patch lethal/gameover commands -> no-op of exact same byte length
            for c in cmds:
                code = c.ivars.get('code')
                if code in (231, 249, 354):
                    cs, ce = c._ivar_spans['code']
                    assert raw[cs] == ord('i')
                    if ce - cs == 3:
                        raw[cs+1:ce] = b'\x01\xff'       # 255 (unused no-op)
                    elif ce - cs == 4:
                        raw[cs+1:ce] = b'\x02\x98\x01'   # 408 (comment cont. no-op)
                    else:
                        raise AssertionError(f"Unexpected code span {code}: {raw[cs:ce]}")
            ev_patched = True
            patched_pages += 1
        if ev_patched:
            patched_events += 1

    # Verify round-trip parse
    m2 = MarshalReader(bytes(raw)).read()
    with open(path, 'wb') as f:
        f.write(raw)
    print(f"Map{map_id:03d}: patched {patched_events} wall-trap events ({patched_pages} pages)")
    return patched_events, patched_pages

total_ev, total_pg = 0, 0
for mid in (2, 6, 59):
    e, p = patch_map_wall_traps(mid)
    total_ev += e
    total_pg += p
print(f"TOTAL PATCHED: {total_ev} events, {total_pg} pages")
