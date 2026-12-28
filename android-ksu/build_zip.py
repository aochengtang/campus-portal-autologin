import os
import zipfile

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT_ZIP = os.path.join(ROOT, "campus_portal_autologin_ksu_v1.1.0.zip")
TARGETS = ["module.prop", "customize.sh", "service.sh"]

with zipfile.ZipFile(OUT_ZIP, "w", zipfile.ZIP_DEFLATED) as zf:
    for name in TARGETS:
        src = os.path.join(ROOT, name)
        with open(src, "rb") as f:
            data = f.read().replace(b"\r\n", b"\n")
        info = zipfile.ZipInfo(name)
        info.external_attr = 0o755 << 16
        zf.writestr(info, data)

print(f"Built: {OUT_ZIP} ({os.path.getsize(OUT_ZIP)} bytes)")
