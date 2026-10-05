#!/usr/bin/env bash
# Unpack the FGEMA test inputs into data/unpacked/ and verify every sha256.
# Needs: xz, sha256sum. Exits non-zero on any mismatch.
set -euo pipefail
cd "$(dirname "$0")"
sha256sum -c SHA256SUMS.xz.txt
mkdir -p unpacked
for f in *.xz; do
    echo "unpacking $f"
    xz -dc "$f" > "unpacked/${f%.xz}"
done
cd unpacked
sha256sum -c ../SHA256SUMS.txt
echo "PASS: all inputs unpacked to data/unpacked/ and verified"
