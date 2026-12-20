#!/usr/bin/env bash
#
# Cache-Aware 课程项目一键脚本
#
#   --full（默认）  检查/安装依赖，运行正确性测试，再运行主实验并追加 results.csv
#   --quick        只检查/安装依赖并运行正确性测试
#   --deps-only    只检查/安装依赖
#   -h, --help     显示帮助
#
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
LAB="$ROOT/src/perflab"
POLYBENCH="$ROOT/src/polybench/polybench-c-4.2.1-beta"
UTIL="$POLYBENCH/utilities"
DERICHE_DIR="$POLYBENCH/medley/deriche"

log()  { printf '[run.sh] %s\n' "$*"; }
die()  { printf '[run.sh] ERROR: %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<'EOF'
用法: bash experiments/run.sh [--full | --quick | --deps-only | -h]

  --full        默认。检查/安装依赖，运行正确性测试，再运行主实验并追加 results.csv
  --quick       检查/安装依赖并运行正确性测试，不运行 cachegrind/计时批处理
  --deps-only   只检查环境并自动安装缺失依赖
  -h, --help    显示本帮助

依赖: build-essential gcc-multilib valgrind git python3 util-linux
平台: x86-64 的 WSL2 或 Ubuntu 22.04/24.04
EOF
}

MODE="full"
case "${1:---full}" in
    --full|full)              MODE="full" ;;
    --quick|quick)            MODE="quick" ;;
    --deps-only|deps)         MODE="deps" ;;
    -h|--help)                usage; exit 0 ;;
    *)                        usage >&2; die "未知参数: $1" ;;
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
    local packages=(build-essential valgrind git python3 gcc-multilib util-linux)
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

    for pkg in gcc make objdump valgrind git python3 taskset; do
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

check_platform
ensure_dependencies

if [[ "$MODE" == "deps" ]]; then
    log "依赖检查完成。"
    exit 0
fi

if [[ ! -f "$LAB/kernels.c" || ! -f "$DERICHE_DIR/deriche.c" ]]; then
    die "src/ 中缺少 kernels.c 或 deriche.c；请先把正确源码放入 src/。"
fi

log "运行正确性测试 ..."
bash "$ROOT/tests/run.sh"

if [[ "$MODE" == "quick" ]]; then
    log "快速验证完成。"
    exit 0
fi

log "运行主实验（Config A/B + 墙钟计时），结果会追加到 experiments/results.csv ..."
bash "$ROOT/experiments/run_benchmark.sh"
log "主实验完成。"
