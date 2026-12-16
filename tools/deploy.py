import glob
import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME_ROOT = r"H:\청년이여 그곳을 나와라"
SRC = os.path.join(ROOT, "Mods")
DST = os.path.join(GAME_ROOT, "Mods")

core_src = os.path.join(ROOT, "CheongnyeonCore.dll")
if os.path.exists(core_src):
    shutil.copy2(core_src, os.path.join(GAME_ROOT, "CheongnyeonCore.dll"))
    print("  -> CheongnyeonCore.dll (game root)")

os.makedirs(DST, exist_ok=True)
files = sorted(glob.glob(os.path.join(SRC, "*.rb")) + glob.glob(os.path.join(SRC, "*.dll")))
for f in files:
    shutil.copy2(f, DST)
    print(f"  -> Mods/{os.path.basename(f)}")
print(f"Deployed {len(files)} mod file(s) to {DST}")
