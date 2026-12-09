"""把 base packs + police 资源注入编译好的瘦 IPA，生成可安装的完整包。

用法：
  python inject_packs.py --app-ipa X.ipa --base-ipa Y.ipa --police DIR --out Z.ipa
"""
import argparse
import os
import sys
import zipfile

CHUNK = 1 << 20


def find_app_dir(zf):
    for name in zf.namelist():
        if name.startswith("Payload/") and name.count("/") == 2 and name.endswith("/"):
            return name.rstrip("/")
    for name in zf.namelist():
        if name.startswith("Payload/") and ".app/" in name:
            return name.split(".app/")[0] + ".app"
    raise SystemExit("IPA 里找不到 Payload/*.app")


def copy_entry(src, info, dst, name):
    zi = zipfile.ZipInfo(name, date_time=info.date_time)
    zi.compress_type = zipfile.ZIP_DEFLATED
    zi.external_attr = info.external_attr
    with src.open(info) as fsrc, dst.open(zi, "w") as fdst:
        while True:
            b = fsrc.read(CHUNK)
            if not b:
                break
            fdst.write(b)


def add_dir(dst, name):
    zi = zipfile.ZipInfo(name + "/", date_time=(2026, 12, 10, 0, 0, 0))
    zi.external_attr = (0o40755 << 16) | 0x10
    dst.writestr(zi, b"")


def add_tree(dst, root, arc_root, prefix=""):
    added = 0
    for cur, dirs, files in os.walk(root):
        dirs.sort()
        rel = os.path.relpath(cur, root).replace("\\", "/")
        if rel == ".":
            rel = ""
        if rel:
            add_dir(dst, f"{arc_root}/{rel}")
        for f in sorted(files):
            full = os.path.join(cur, f)
            arc = f"{arc_root}/{rel}/{f}" if rel else f"{arc_root}/{f}"
            zi = zipfile.ZipInfo(arc, date_time=(2026, 12, 10, 0, 0, 0))
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.external_attr = 0o100644 << 16
            with open(full, "rb") as fsrc, dst.open(zi, "w") as fdst:
                while True:
                    b = fsrc.read(CHUNK)
                    if not b:
                        break
                    fdst.write(b)
            added += 1
            if added % 5 == 0:
                print(f"  + {arc}", flush=True)
    return added


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--app-ipa", required=True)
    ap.add_argument("--base-ipa", required=True)
    ap.add_argument("--police", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    with zipfile.ZipFile(args.app_ipa) as app:
        app_dir = find_app_dir(app)
    print("app:", app_dir)

    if os.path.exists(args.out):
        os.remove(args.out)

    with zipfile.ZipFile(args.app_ipa) as app, \
         zipfile.ZipFile(args.base_ipa) as base, \
         zipfile.ZipFile(args.out, "w", zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=True) as out:

        # 1. 复制 App 本体（跳过可能存在的旧 packs）
        for info in app.infolist():
            name = info.filename
            if name.endswith("/packs/") or "/packs/" in name:
                continue
            if name.endswith("/"):
                add_dir(out, name.rstrip("/"))
                continue
            copy_entry(app, info, out, name)

        # 2. 从底包里搬 radio / music / npc
        add_dir(out, f"{app_dir}/packs")
        for info in base.infolist():
            name = info.filename
            if "/packs/" not in name:
                continue
            if name.endswith("/"):
                continue
            pack = name.split("/packs/")[1].split("/")[0]
            if pack not in ("radio", "music", "npc"):
                continue
            rel = name.split("/packs/")[1]
            arc = f"{app_dir}/packs/{rel}"
            d = os.path.dirname(arc)
            add_dir(out, d)
            copy_entry(base, info, out, arc)
            print("  + base:", rel, flush=True)

        # 3. 警频
        n = add_tree(out, args.police, f"{app_dir}/packs/police")
        print(f"police files: {n}")

    size = os.path.getsize(args.out)
    print(f"DONE {args.out} {size} bytes ({size/1024/1024/1024:.2f} GB)")


if __name__ == "__main__":
    main()
