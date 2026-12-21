# CS2202 Course Project · Cache-Aware Program Optimization

面向 Cache 的程序优化：改写 `rotate`、`smooth` 与 Deriche 的访存顺序和数据布局，在保证正确性的前提下减少 cache miss、缩短运行时间。

- 团队：**milk_dragon**（Group 6）
- 成员：丁胡斌（dhb）、温知棉（wzm）、舒怡轩（syx）
- 当前阶段：源码、正确性测试和主实验数据已进入仓库；报告与 Slides 仍待完成。

## 环境

- x86-64 的 WSL2 或 Ubuntu 22.04 / 24.04（Apple Silicon 无法运行 Valgrind 与本项目的计时代码）
- 依赖：`build-essential valgrind git python3 gcc-multilib util-linux`
- `experiments/run.sh` 会检测依赖，并在 Debian/Ubuntu 上通过 `apt-get` 自动安装缺失项。

## 构建与复现

在 WSL / Ubuntu 的仓库根目录：

```bash
bash experiments/run.sh --deps-only   # 只检查/自动安装依赖
bash experiments/run.sh --quick       # 依赖检查 + 正确性测试
bash experiments/run.sh               # 完整流程：正确性测试 + 主实验（追加 results.csv）
bash tests/run.sh                     # 只跑正确性测试
bash experiments/run_objdump_analysis.sh  # 复现 -O2/-O3 反汇编检查
```

完整模式会调用 `experiments/run_benchmark.sh`，重新编译并运行 3 个 kernel、2 个版本、Config A/B 的 cachegrind 测量和本机墙钟计时。脚本会向 `experiments/results.csv` **追加**一个批次，不会覆盖已有数据。

## 正确性测试

`tests/` 中包含：

- `tests/run.sh`：测试入口
- `tests/test_image.c`：rotate / smooth 与 naive baseline 的逐像素对比，覆盖 1、奇数、分块边界等 22 个尺寸，同时检查源图未被改写
- `tests/test_deriche.c`：Deriche 优化版与仓库 naive baseline 的逐字节对比；测试尺寸包括 1×1、2×3、17×33、32×32、512×544、1024×1032
- 课程 `driver -g` 内置检查也会在 `tests/run.sh` 中执行

当前 Deriche 采用严格逐字节一致判据；若以后改变数据类型或允许浮点重排，需要重新确定并记录误差容限。

## 目录结构

```text
.
├── README.md
├── src/                         # perflab / PolyBench Deriche 源码
├── tests/                       # 正确性与边界测试
├── experiments/
│   ├── run.sh                   # 主入口
│   ├── run_benchmark.sh         # cachegrind + 墙钟计时批处理
│   ├── measure.c                # 测量/校验程序
│   ├── results.csv              # 主实验原始数据（480 条）
│   ├── cache_performance_results.md
│   ├── objdump_analysis.md      # -O2/-O3 内层循环对比
│   ├── baseline_estimate_comparison.csv
│   ├── prediction_results.csv
│   ├── supplementary_results.csv
│   └── figures/zh/              # 6 张中文图表（PNG/SVG/汇总 PDF）
├── report.pdf                   # 待替换
└── slides.pdf                   # 待替换
```

## 当前结果摘要

- Rotate 大图：D1 缺失下降 **79.06%**，本机墙钟加速约 **1.65×**
- Smooth 大图：实际加速约 **5.97×**；总访存减少约 **79%**，D1 缺失基本不变
- Deriche 大图（Config A）：D1 缺失下降 **42.69%**，LLd 下降 **71.24%**，本机墙钟加速约 **2.02×**
- Config B 下 Deriche 的 LLd 降幅缩小到 **39.71%**；Rotate / Smooth 的主要结论不变
- 详细数据、手算对比、正确性证据和补测预测见 `experiments/cache_performance_results.md`

## 当前进度

- [x] 优化源码与 baseline
- [x] 正确性测试（内置检查 + rotate/smooth 边界测试 + Deriche 对比）
- [x] `experiments/run.sh` 一键入口与依赖自动安装
- [x] Config A/B、480 条主实验数据、补充实验、中文图表
- [x] `-O2` / `-O3` 的 `objdump` 对比（`experiments/objdump_analysis.md`）
- [ ] 报告与 Slides（`report.pdf`、`slides.pdf` 仍为占位）
- [ ] 贡献声明、路线图、5–10 条关键提示词
- [ ] 主实验逐项优化的历史事前预测与中间版本证据（现有补充预测见 `prediction_results.csv`，报告已说明证据边界）

## 数据字段

`experiments/results.csv`：

```text
run_id,timestamp,commit,round,config,kernel,variant,metric,size,dtype,value,unit,tool,notes
```

## Cache 配置

- **Config A（课程固定）**：D1 = 32 KiB, 8-way, 64 B；LL = 8 MiB, 16-way, 64 B。
  cachegrind：`--D1=32768,8,64 --LL=8388608,16,64`
- **Config B**：Intel Core i7-1165G7，D1 = 48 KiB, 12-way, 64 B；LL（L3）= 12 MiB, 12-way, 64 B。
  cachegrind：`--D1=49152,12,64 --LL=12582912,12,64`

Config B 的来源引用与建模局限见 `experiments/cache_performance_results.md`。
