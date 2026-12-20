#!/usr/bin/env bash
#
# 正确性与边界测试入口。
# 用法: bash tests/run.sh
#
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
LAB="$ROOT/src/perflab"
PB="$ROOT/src/polybench/polybench-c-4.2.1-beta"
UTIL="$PB/utilities"
DERICHE_DIR="$PB/medley/deriche"

log() { printf '[tests] %s\n' "$*"; }
die() { printf '[tests] ERROR: %s\n' "$*" >&2; exit 1; }

[[ -f "$LAB/kernels.c" ]] || die "缺少 $LAB/kernels.c"
[[ -f "$DERICHE_DIR/deriche.c" ]] || die "缺少 $DERICHE_DIR/deriche.c"

TMP="$(mktemp -d "${TMPDIR:-/tmp}/cache-aware-tests.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

# 1. 课程内置检查。clock.c 只为 i386 启用 x86 计数器；这里用 64 位编译，
#    因此仅在编译输入流中扩大架构判断，driver.c 与 kernels.c 保持原样。
log "1/3 Perflab 内置正确性检查 ..."
sed 's/^#ifdef __i386__$/#if defined(__i386__) || defined(__x86_64__)/' "$LAB/clock.c" |
    gcc -O2 -g -m64 -I"$LAB" \
        "$LAB/driver.c" "$LAB/kernels.c" "$LAB/fcyc.c" \
        -x c - -lm -o "$TMP/perflab_driver"

if ! "$TMP/perflab_driver" -g >"$TMP/perflab_driver.log" 2>&1; then
    tail -n 40 "$TMP/perflab_driver.log" >&2
    die "Perflab 内置检查进程返回非零"
fi
if grep -qi 'failed correctness' "$TMP/perflab_driver.log"; then
    tail -n 40 "$TMP/perflab_driver.log" >&2
    die "Perflab 内置检查失败"
fi
grep -q 'bestscores:' "$TMP/perflab_driver.log" || die "Perflab 内置检查未输出 bestscores"
log "    PASS（rotate / smooth）"

# 2. 图像 kernel 的边界尺寸测试：包含 1、奇数、分块边界和非 2 的幂尺寸。
log "2/3 rotate / smooth 边界测试 ..."
gcc -O2 -g -m64 -I"$LAB" \
    "$ROOT/tests/test_image.c" "$LAB/kernels.c" \
    -lm -o "$TMP/test_image"
"$TMP/test_image"

# 3. Deriche：与仓库 naive baseline 逐字节比较。
#    前两组覆盖小于分块尺寸的退化情况；17x33 覆盖行、列两侧的尾部；
#    后三组覆盖正常分块与课程实验的大尺寸。
log "3/3 Deriche 正确性测试 ..."
for wh in 1:1 2:3 17:33 32:32 512:544 1024:1032; do
    w="${wh%:*}"
    h="${wh#*:}"
    exe="$TMP/test_deriche_${w}x${h}"
    gcc -O2 -g -m64 -DW="$w" -DH="$h" \
        -I"$LAB" -I"$UTIL" -I"$DERICHE_DIR" \
        "$ROOT/tests/test_deriche.c" "$UTIL/polybench.c" \
        -lm -o "$exe"
    "$exe"
done

log "全部正确性与边界测试通过。"
