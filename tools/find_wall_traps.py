import glob, os
from parse_vx_traps import load_rvdata, decode_str, BASE

map_infos = load_rvdata(os.path.join(BASE, "MapInfos.rvdata"))
map_names = {mid: decode_str(info.ivars.get("name", "")) for mid, info in map_infos.items()}

for mpath in sorted(glob.glob(os.path.join(BASE, "Map[0-9][0-9][0-9].rvdata"))):
    mid = int(os.path.basename(mpath)[3:6])
    m = load_rvdata(mpath)
    events = m.ivars.get("events", {})
    for eid in sorted(events):
        ev = events[eid]
        ename = decode_str(ev.ivars.get("name", ""))
        ex, ey = ev.ivars.get("x"), ev.ivars.get("y")
        hit = "벽" in ename
        pages_info = []
        for pidx, page in enumerate(ev.ivars.get("pages", []), 1):
            trig = page.ivars.get("trigger", 0)
            cmds = page.ivars.get("list", [])
            pics = [decode_str(c.ivars.get("parameters", [None, ""])[1]) for c in cmds if c.ivars.get("code") == 231 and len(c.ivars.get("parameters", [])) > 1]
            texts = [decode_str(c.ivars.get("parameters", [""])[0]) for c in cmds if c.ivars.get("code") == 401]
            jtxt = " / ".join(texts)
            has_go_pic = any("gameover" in p.lower() for p in pics)
            if "벽" in jtxt and has_go_pic:
                hit = True
            if hit or ("벽" in jtxt and trig in (1, 2, 3, 4)):
                pages_info.append(f"P{pidx}[trig={trig}] pics={pics} text={jtxt[:80]}")
        if hit and pages_info:
            print(f"Map{mid:03d}({map_names.get(mid)}) EV{eid:03d} '{ename}' ({ex},{ey}):")
            for pi in pages_info:
                print("  ", pi)
