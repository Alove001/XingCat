#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
out=XingXian-Pro-v9-final-source.tar.gz
rm -f "$out"
cat XingXian-Pro-v9-final-source.tar.gz.?? > "$out"
python3 - <<'PY'
import hashlib, pathlib
p=pathlib.Path("XingXian-Pro-v9-final-source.tar.gz")
print(p.name, p.stat().st_size, hashlib.sha256(p.read_bytes()).hexdigest())
PY
tar -tzf "$out" >/dev/null
echo "source merge ok"
