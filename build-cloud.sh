#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export LC_ALL=en_US.UTF-8
ver="${1:-all}"
case "$ver" in v8|v9|all|check) ;; *) echo 'Usage: bash build-cloud.sh [v8|v9|all|check]'; exit 2;; esac
base="$PWD"
work="$(mktemp -d "$base/.build-XXXXXXXX")"
echo "工作目录 $work"
if [ -f XingXian.bundle ]; then
    cp XingXian.bundle "$work/"
else
    cat XingXian.bundle.* > "$work/XingXian.bundle"
fi
cp SHA256SUMS "$work/"
(cd "$work"; shasum -a 256 -c SHA256SUMS)
git clone -q "$work/XingXian.bundle" "$work/src"
for folder in XingXian-v8 XingXian-Pro-v9; do
    bash -n "$work/src/$folder/build-xingxian.sh"
done
if [ "$ver" = check ]; then echo '源码已还原并校验'; exit 0; fi
out="$base/artifacts/$(basename "$work")"
mkdir -p "$out"
build_one() (
    set -euo pipefail
    cd "$work/src/$1"
    bash build-xingxian.sh
    ipa="$1-unsigned.ipa"
    cp "$ipa" "$out/"
    cd "$out"
    shasum -a 256 "$ipa" > "$ipa.sha256"
    wc -c "$ipa" | tee "$ipa.bytes"
    split -b 18000000 "$ipa" "$ipa."
    cat "$ipa".[a-z][a-z] | cmp - "$ipa"
    cat "$ipa.sha256"
)
status=0
if [ "$ver" != v9 ]; then
    set +e
    build_one XingXian-v8
    ret=$?
    set -e
    if [ "$ret" != 0 ]; then status=1; echo "v8 构建失败"; fi
fi
if [ "$ver" != v8 ]; then
    set +e
    build_one XingXian-Pro-v9
    ret=$?
    set -e
    if [ "$ret" != 0 ]; then status=1; echo "v9 构建失败"; fi
fi
echo "产物目录 $out"
exit "$status"
