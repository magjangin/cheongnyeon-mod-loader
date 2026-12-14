import struct, os, shutil
from parse_vx_traps import MarshalReader, decode_str

GAME_DIR = r"H:\청년이여 그곳을 나와라"
ORIG_ARC = os.path.join(GAME_DIR, "Game.rgss2a")
BAK_ARC = os.path.join(GAME_DIR, "Game.rgss2a.bak")
UNPACKED_DATA = r"C:\Users\화평\.gemini\antigravity\brain\404800d7-922f-4fad-ae22-fadc9c09535a\scratch\rgss2a_unpacked\Data"

if not os.path.exists(BAK_ARC):
    shutil.copy2(ORIG_ARC, BAK_ARC)
    print("Backed up original Game.rgss2a -> Game.rgss2a.bak")

# Read original entries in exact order from backup
entries = []
with open(BAK_ARC, "rb") as f:
    assert f.read(8) == b"RGSSAD\x00\x01"
    key = 0xDEADCAFE
    def next_key():
        global key
        k = key
        key = (key * 7 + 3) & 0xFFFFFFFF
        return k
    while True:
        raw_len = f.read(4)
        if len(raw_len) < 4:
            break
        name_len = struct.unpack("<I", raw_len)[0] ^ next_key()
        name_bytes = bytearray(f.read(name_len))
        for i in range(name_len):
            name_bytes[i] ^= (next_key() & 0xFF)
        size = struct.unpack("<I", f.read(4))[0] ^ next_key()
        file_key = key
        data = bytearray(f.read(size))
        for i in range(0, size, 4):
            kb = struct.pack("<I", file_key)
            for j in range(4):
                if i + j < size:
                    data[i + j] ^= kb[j]
            file_key = (file_key * 7 + 3) & 0xFFFFFFFF
        name_str = name_bytes.decode("cp949", errors="replace")
        # Replace patched Map002, Map006, Map059, and scripts.rvdata
        if name_str.lower() in (r"data\map002.rvdata", r"data\map006.rvdata", r"data\map059.rvdata", r"data\scripts.rvdata"):
            patched_path = os.path.join(UNPACKED_DATA, os.path.basename(name_str))
            data = open(patched_path, "rb").read()
            print("Substituted patched:", name_str, len(data), "bytes")
        entries.append((bytes(name_bytes), bytes(data)))

# Write repacked Game.rgss2a
tmp_arc = ORIG_ARC + ".tmp"
with open(tmp_arc, "wb") as out:
    out.write(b"RGSSAD\x00\x01")
    key = 0xDEADCAFE
    def next_key_w():
        global key
        k = key
        key = (key * 7 + 3) & 0xFFFFFFFF
        return k
    for name_bytes, data in entries:
        out.write(struct.pack("<I", len(name_bytes) ^ next_key_w()))
        enc_name = bytearray(name_bytes)
        for i in range(len(enc_name)):
            enc_name[i] ^= (next_key_w() & 0xFF)
        out.write(enc_name)
        out.write(struct.pack("<I", len(data) ^ next_key_w()))
        file_key = key
        enc_data = bytearray(data)
        for i in range(0, len(enc_data), 4):
            kb = struct.pack("<I", file_key)
            for j in range(4):
                if i + j < len(enc_data):
                    enc_data[i + j] ^= kb[j]
            file_key = (file_key * 7 + 3) & 0xFFFFFFFF
        out.write(enc_data)

os.replace(tmp_arc, ORIG_ARC)
print("Repacked Game.rgss2a:", os.path.getsize(ORIG_ARC), "bytes (orig:", os.path.getsize(BAK_ARC), "bytes)")

# Verify repacked archive by reading back all 358 entries and validating patched maps
verified_count = 0
with open(ORIG_ARC, "rb") as f:
    assert f.read(8) == b"RGSSAD\x00\x01"
    key = 0xDEADCAFE
    def next_key_v():
        global key
        k = key
        key = (key * 7 + 3) & 0xFFFFFFFF
        return k
    while True:
        raw_len = f.read(4)
        if len(raw_len) < 4:
            break
        name_len = struct.unpack("<I", raw_len)[0] ^ next_key_v()
        name_bytes = bytearray(f.read(name_len))
        for i in range(name_len):
            name_bytes[i] ^= (next_key_v() & 0xFF)
        size = struct.unpack("<I", f.read(4))[0] ^ next_key_v()
        file_key = key
        data = bytearray(f.read(size))
        for i in range(0, size, 4):
            kb = struct.pack("<I", file_key)
            for j in range(4):
                if i + j < size:
                    data[i + j] ^= kb[j]
            file_key = (file_key * 7 + 3) & 0xFFFFFFFF
        name_str = name_bytes.decode("cp949", errors="replace")
        if name_str in (r"Data\Map002.rvdata", r"Data\Map006.rvdata", r"Data\Map059.rvdata"):
            m = MarshalReader(bytes(data)).read()
            remaining = 0
            for ev in m.ivars["events"].values():
                if "벽" in decode_str(ev.ivars.get("name", "")):
                    for pg in ev.ivars.get("pages", []):
                        for c in pg.ivars.get("list", []):
                            if c.ivars.get("code") in (231, 249, 354):
                                remaining += 1
            assert remaining == 0, f"{name_str} still has {remaining} wall-trap cmds!"
            print("Verified clean:", name_str)
        verified_count += 1

print("Verified all", verified_count, "entries in repacked Game.rgss2a!")
