#!/usr/bin/env bash
#
# Cache-Aware 课程项目一键脚本
#
# 当前（框架阶段）支持的参数：
#   --deps-only   只检查/安装依赖后退出
#   --quick       默认。检查/安装依赖；src/ 中有源码时再构建并运行冒烟检查
#   -h, --help    显示帮助
#
# 完整实验（cachegrind、墙钟时间、Config A/B、结果写入 results.csv）会在
# 优化实现与正确性测试接入后扩展；当前版本只验证仓库和工具链可用。
#
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
LAB="$ROOT/src/perflab"
POLYBENCH="$ROOT/src/polybench/polybench-c-4.2.1-beta"
UTIL="$POLYBENCH/utilities"
DERICHE_DIR="$POLYBENCH/medley/deriche"
QUICK_BUILD="$ROOT/build/quick"

log()  { printf '[run.sh] %s\n' "$*"; }
warn() { printf '[run.sh] WARNING: %s\n' "$*" >&2; }
die()  { printf '[run.sh] ERROR: %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<'EOF'
用法: bash experiments/run.sh [--quick | --deps-only | -h]

  --quick       检查环境、自动安装缺失依赖；src/ 中有源码时再编译并冒烟检查（默认）
  --deps-only   只检查环境并自动安装缺失依赖
  -h, --help    显示本帮助

依赖: build-essential gcc-multilib valgrind git python3
平台: x86-64 的 WSL2 或 Ubuntu 22.04/24.04
EOF
}

MODE="quick"
case "${1:---quick}" in
    --quick|quick)      MODE="quick" ;;
    --deps-only|deps)   MODE="deps" ;;
    -h|--help)          usage; exit 0 ;;
    *)                  usage >&2; die "未知参数: $1" ;;
esac
if (( $# > 1 )); then
    usage >&2
    die "一次只接受一个参数"
fi

check_platform() {
    local os arch
    os="$(uname -s 2>/dev/null || true)"
    arch="$(uname -m 2>/dev/null || true)"

    case "$os" in
        Linux) ;;
        MINGW*|MSYS*|CYGWIN*)
            die "检测到 Windows 命令行环境。请进入 WSL2 或 Ubuntu 后运行，例如: wsl -d Ubuntu-24.04"
            ;;
        *)
            die "当前系统不是 Linux（$os）。请使用 x86-64 的 WSL2 或 Ubuntu 22.04/24.04。"
            ;;
    esac
    [[ "$arch" == "x86_64" ]] || die "需要 x86-64 平台（当前: $arch）；Apple Silicon 无法运行本项目的计时代码。"
    if grep -qi microsoft /proc/version 2>/dev/null; then
        log "检测到 WSL（$(uname -r)）"
    else
        log "平台: $(uname -srm)"
    fi
}

run_as_root() {
    if (( EUID == 0 )); then
        "$@"
    else
        command -v sudo >/dev/null 2>&1 || die "需要 root 权限安装依赖，但系统没有 sudo。"
        sudo "$@"
    fi
}

can_build_m32() {
    local td rc=0
    td="$(mktemp -d)"
    printf 'int main(void){return 0;}\n' > "$td/t.c"
    gcc -m32 "$td/t.c" -o "$td/t" >/dev/null 2>&1 || rc=1
    rm -rf "$td"
    return "$rc"
}

ensure_dependencies() {
    local packages=(build-essential valgrind git python3 gcc-multilib)
    local missing=()
    local pkg

    command -v apt-get >/dev/null 2>&1 || \
        die "未找到 apt-get。请手动安装: ${packages[*]}"

    for pkg in "${packages[@]}"; do
        if ! dpkg -s "$pkg" >/dev/null 2>&1; then
            missing+=("$pkg")
        fi
    done

    if (( ${#missing[@]} > 0 )); then
        log "缺少依赖，自动安装: ${missing[*]}"
        log "此步骤需要联网，并可能要求 sudo 密码。"
        run_as_root env DEBIAN_FRONTEND=noninteractive apt-get update
        run_as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${missing[@]}"
    else
        log "基础依赖已安装"
    fi

    for pkg in gcc make objdump valgrind git python3; do
        command -v "$pkg" >/dev/null 2>&1 || die "安装后仍找不到命令: $pkg"
    done

    # perflab 的课程 Makefile 使用 -m32；缺 32 位头文件时补装。
    if ! can_build_m32; then
        log "当前无法用 gcc -m32 编译，补装 32 位开发库 ..."
        run_as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends gcc-multilib libc6-dev-i386
        can_build_m32 || die "gcc -m32 仍不可用；请检查 gcc-multilib / libc6-dev-i386。"
    fi
    log "工具链检查通过（gcc -m32 可用）"
}

build_baseline() {
    mkdir -p "$QUICK_BUILD"

    log "编译 perflab baseline（-m32 -O2）..."
    gcc -O2 -m32 -g -Wall -I "$LAB" \
        "$LAB/driver.c" "$LAB/fcyc.c" "$LAB/clock.c" "$LAB/kernels.c" \
        -lm -o "$QUICK_BUILD/perflab_driver"

    log "编译 Deriche baseline（MINI_DATASET，-O2）..."
    gcc -O2 -g -DMINI_DATASET -I "$UTIL" -I "$DERICHE_DIR" \
        "$UTIL/polybench.c" "$DERICHE_DIR/deriche.c" \
        -lm -o "$QUICK_BUILD/deriche_mini"
}

run_quick() {
    if [[ ! -f "$LAB/kernels.c" || ! -f "$DERICHE_DIR/deriche.c" ]]; then
        log "src/ 中尚无完整源码（缺少 perflab 或 Deriche），跳过编译与冒烟检查。"
        log "将源码放入 src/ 后重新运行本脚本。"
        return 0
    fi

    build_baseline

    log "运行 perflab 内置正确性检查（只检查 rotate / smooth 和计时）..."
    local driver_log="$QUICK_BUILD/perflab_driver.log"
    set +e
    "$QUICK_BUILD/perflab_driver" -g >"$driver_log" 2>&1
    local rc=$?
    set -e
    if (( rc != 0 )) || grep -qi "failed correctness check" "$driver_log"; then
        tail -n 40 "$driver_log" >&2 || true
        die "perflab 内置正确性检查失败，完整日志: $driver_log"
    fi
    log "perflab 检查通过；日志: $driver_log"

    log "试运行 Deriche baseline（MINI）..."
    "$QUICK_BUILD/deriche_mini" >/dev/null

    log "冒烟检查全部通过。"
    cat <<EOF

当前为仓库框架阶段，已完成:
  - 环境检测与缺失依赖自动安装
  - perflab / Deriche baseline 编译
  - perflab 内置正确性检查与 Deriche 试运行

接下来由团队按分工接入:
  - 舒怡轩: 在 src/ 导入或实现优化代码
  - 温知棉: baseline 手算/cachegrind、正确性测试、Config B 与结果图表
  - 丁胡斌: 扩展本脚本的完整实验模式、汇总完整数据与报告
EOF
}

check_platform
ensure_dependencies

if [[ "$MODE" == "deps" ]]; then
    log "依赖检查完成。"
    exit 0
fi

run_quick
