#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
out=XingXian-Pro-v9-final-unsigned.ipa
rm -f "$out"
cat XingXian-Pro-v9-final-unsigned.ipa.?? > "$out"
python3 - <<'PY'
import hashlib, pathlib
p=pathlib.Path("XingXian-Pro-v9-final-unsigned.ipa")
h=hashlib.sha256(p.read_bytes()).hexdigest()
print(p.name, p.stat().st_size, h)
expect=pathlib.Path("SHA256SUMS").read_text().split()[0]
if h!=expect:
    raise SystemExit("SHA-256 mismatch")
print("merge ok")
PY
