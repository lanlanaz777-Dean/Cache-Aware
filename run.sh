#!/usr/bin/env bash
# 根目录便捷入口：等价于 bash experiments/run.sh <args>
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
exec bash "$ROOT/experiments/run.sh" "$@"
