import glob
import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "Mods")
DST = r"H:\청년이여 그곳을 나와라\Mods"

os.makedirs(DST, exist_ok=True)
files = sorted(glob.glob(os.path.join(SRC, "*.rb")) + glob.glob(os.path.join(SRC, "*.dll")))
for f in files:
    shutil.copy2(f, DST)
    print(f"  -> {os.path.basename(f)}")
print(f"Deployed {len(files)} file(s) to {DST}")
