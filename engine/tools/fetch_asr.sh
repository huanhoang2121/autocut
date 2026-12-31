#!/usr/bin/env bash
# macOS counterpart of fetch_asr.ps1: downloads the speech recognition bundle
# (F-036) into engine/assets/asr and checks every file against bundle.json.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../assets/asr"
exec python3 - <<'PY'
import hashlib, json, os, shutil, tarfile, tempfile, urllib.request

def sha(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for part in iter(lambda: f.read(1 << 20), b""):
            h.update(part)
    return h.hexdigest()

def get(url, to):
    with urllib.request.urlopen(url) as r, open(to, "wb") as f:
        shutil.copyfileobj(r, f)

with tempfile.TemporaryDirectory() as tmp:
    for f in json.load(open("bundle.json"))["files"]:
        if f.get("os", "macos") != "macos":
            continue
        name = f["name"]
        if os.path.exists(name) and sha(name) == f["sha256"]:
            print("ok     ", name)
            continue
        new = os.path.join(tmp, name)
        if "archive" in f:
            pack = os.path.join(tmp, os.path.basename(f["archive"]))
            if not os.path.exists(pack):
                get(f["archive"], pack)
                if sha(pack) != f["archiveSha256"]:
                    raise SystemExit("Wrong checksum: " + f["archive"])
            with tarfile.open(pack) as t:
                member = next(m for m in t if m.isfile() and m.name.endswith("/" + f["path"] + name))
                with t.extractfile(member) as src, open(new, "wb") as dst:
                    shutil.copyfileobj(src, dst)
        else:
            get(f["url"], new)
        if sha(new) != f["sha256"]:
            raise SystemExit("Wrong checksum: %s %d %s" % (name, os.path.getsize(new), sha(new)))
        shutil.copy(new, name)
        print("fetched", name)
PY
