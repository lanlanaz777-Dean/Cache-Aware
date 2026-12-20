#!/usr/bin/env bash
#
# 复现 experiments/objdump_analysis.md 中的 -O2 / -O3 反汇编检查。
# 用法: bash experiments/run_objdump_analysis.sh
# 产物写入 build/objdump/（已被 .gitignore 忽略）。
#
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PER="$ROOT/src/perflab"
PB="$ROOT/src/polybench/polybench-c-4.2.1-beta"
DER="$PB/medley/deriche"
UTIL="$PB/utilities"
OUT="$ROOT/build/objdump"
mkdir -p "$OUT"

for opt in 2 3; do
    gcc -O"$opt" -m64 -I"$PER" -c "$PER/kernels.c" -o "$OUT/perflab_O$opt.o"
    gcc -O"$opt" -m64 -I"$PER" \
        -fopt-info-vec-all="$OUT/perflab_O$opt.vec" \
        -c "$PER/kernels.c" -o "$OUT/perflab_O$opt.vec.o"
    gcc -O"$opt" -m64 -DW=1024 -DH=1032 -I"$UTIL" -I"$DER" \
        -c "$DER/deriche.c" -o "$OUT/deriche_O$opt.o"
    objdump -d -Mintel "$OUT/perflab_O$opt.o" > "$OUT/perflab_O$opt.asm"
    objdump -d -Mintel "$OUT/deriche_O$opt.o" > "$OUT/deriche_O$opt.asm"
    gcc -O"$opt" -m64 -DW=1024 -DH=1032 -I"$UTIL" -I"$DER" \
        -fopt-info-vec-all="$OUT/deriche_O$opt.vec" \
        -c "$DER/deriche.c" -o "$OUT/deriche_O$opt.vec.o"
done

python3 - "$OUT" <<'PY'
import re
import sys
from pathlib import Path

out = Path(sys.argv[1])
packed = re.compile(r"\b(movaps|movups|movdqa|movdqu|mulps|addps|subps|shufps|unpcklps|unpckhps)\b")

def function_body(path: Path, name: str) -> list[str]:
    lines = path.read_text().splitlines()
    body: list[str] = []
    inside = False
    for line in lines:
        if re.match(r"^[0-9a-f]+ <" + re.escape(name) + r"(\.|>|:)", line):
            inside = True
            continue
        if inside and re.match(r"^[0-9a-f]+ <", line):
            break
        if inside:
            body.append(line)
    return body

for opt in ("2", "3"):
    vec = (out / f"deriche_O{opt}.vec").read_text().splitlines()
    optimized = []
    seen = set()
    for line in vec:
        if "optimized:" not in line:
            continue
        # GCC may report the same loop once with an absolute path and once
        # with a relative path; normalize to the repository-relative form.
        normalized = re.sub(r"^.*?(src/polybench/)", r"\1", line)
        if normalized not in seen:
            seen.add(normalized)
            optimized.append(normalized)
    packed_count = sum(1 for line in function_body(out / f"deriche_O{opt}.asm", "kernel_deriche")
                       if packed.search(line))
    image_asm = (out / f"perflab_O{opt}.asm").read_text().splitlines()
    image_packed = sum(1 for line in image_asm if packed.search(line))
    image_vec = (out / f"perflab_O{opt}.vec").read_text().splitlines()
    image_optimized = {
        re.sub(r"^.*?(src/perflab/)", r"\1", line)
        for line in image_vec if "optimized:" in line
    }
    print(f"O{opt}: kernel_deriche packed SSE instructions = {packed_count}")
    print(f"O{opt}: perflab packed SSE instructions = {image_packed}")
    print(f"O{opt}: perflab GCC optimized messages = {len(image_optimized)}")
    print(f"O{opt}: unique GCC optimized messages = {len(optimized)}")
    for line in optimized:
        print("   ", line)
PY
