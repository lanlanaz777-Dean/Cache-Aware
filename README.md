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
- [x] 报告与 Slides（`report.pdf`、`slides.pdf` 仍为占位）
- [x] 贡献声明、路线图、5–10 条关键提示词
- [x] 主实验逐项优化的历史事前预测与中间版本证据（现有补充预测见 `prediction_results.csv`，报告已说明证据边界）

## 数据字段

`experiments/results.csv`：

```text
run_id,timestamp,commit,round,config,kernel,variant,metric,size,dtype,value,unit,tool,notes
```

## 演示时查看实验结果

以下命令只读取 `experiments/results.csv`，不会重新运行实验。默认使用幻灯片对应的批次 `benchmark.zwWyb3FT`；要查看其他批次时，只改第一行的 `BATCH` 即可。

字段含义：`accesses` 为 Config A 的 `Dr + Dw`；`D1`、`LLd` 是 Config A 下的 miss 数；`rate` 是 D1 miss rate；`median` 是本机实际运行时间的中位数；`speedup` 由两个版本的 `median` 计算。

### 一次显示 Rotate / Smooth / Deriche

```bash
BATCH=benchmark.zwWyb3FT

awk -F, -v batch="$BATCH" '
  $1==batch && $5=="A" &&
  (($6=="rotate" || $6=="smooth") && $9=="1032x1032" ||
   $6=="deriche" && $9=="1024x1032") {
    if ($8=="Dr" || $8=="Dw") access[$6 SUBSEP $7]+=$11;
    if ($8=="D1_misses") d1[$6 SUBSEP $7]=$11;
    if ($8=="LLd_misses") ll[$6 SUBSEP $7]=$11;
    if ($8=="D1_miss_rate") rate[$6 SUBSEP $7]=$11;
  }

  $1==batch && $5=="native" &&
  (($6=="rotate" || $6=="smooth") && $9=="1032x1032" ||
   $6=="deriche" && $9=="1024x1032") &&
  $8=="median_ms" {
    time[$6 SUBSEP $7]=$11;
  }

  END {
    for (k=1; k<=3; k++) {
      kernel=(k==1 ? "rotate" : k==2 ? "smooth" : "deriche");
      printf "\n%s\n", kernel;
      for (i=1; i<=2; i++) {
        v=(i==1 ? "baseline" : "optimized");
        printf "  %-9s accesses=%d D1=%d LLd=%d rate=%.2f%% median=%s ms\n",
               v, access[kernel SUBSEP v], d1[kernel SUBSEP v],
               ll[kernel SUBSEP v], rate[kernel SUBSEP v],
               time[kernel SUBSEP v];
      }
      printf "  speedup = %.2fx\n",
             time[kernel SUBSEP "baseline"] / time[kernel SUBSEP "optimized"];
    }
  }' experiments/results.csv
```

示例输出（`benchmark.zwWyb3FT`）：

```text
rotate
  baseline  accesses=4260109 D1=1198158 LLd=200472 rate=28.13% median=1.090137 ms
  optimized accesses=4411571 D1=250848 LLd=200473 rate=5.69% median=0.659734 ms
  speedup = 1.65x

smooth
  baseline  accesses=62794142 D1=199701 LLd=199701 rate=0.32% median=9.769467 ms
  optimized accesses=12970992 D1=199702 LLd=199702 rate=1.54% median=1.636664 ms
  speedup = 5.97x

deriche
  baseline  accesses=16908463 D1=4887508 LLd=718498 rate=28.91% median=9.197419 ms
  optimized accesses=30010087 D1=2800948 LLd=206617 rate=9.33% median=4.555177 ms
  speedup = 2.02x
```

### 只显示 Rotate

```bash
BATCH=benchmark.zwWyb3FT

awk -F, -v batch="$BATCH" '
  $1==batch && $5=="A" && $6=="rotate" && $9=="1032x1032" {
    if ($8=="Dr" || $8=="Dw") access[$7]+=$11;
    if ($8=="D1_misses") d1[$7]=$11;
    if ($8=="LLd_misses") ll[$7]=$11;
    if ($8=="D1_miss_rate") rate[$7]=$11;
  }
  $1==batch && $5=="native" && $6=="rotate" && $9=="1032x1032" && $8=="median_ms" {
    time[$7]=$11;
  }
  END {
    printf "\nrotate\n";
    for (i=1; i<=2; i++) {
      v=(i==1 ? "baseline" : "optimized");
      printf "  %-9s accesses=%d D1=%d LLd=%d rate=%.2f%% median=%s ms\n",
             v, access[v], d1[v], ll[v], rate[v], time[v];
    }
    printf "  speedup = %.2fx\n", time["baseline"] / time["optimized"];
  }' experiments/results.csv
```

### 只显示 Smooth

```bash
BATCH=benchmark.zwWyb3FT

awk -F, -v batch="$BATCH" '
  $1==batch && $5=="A" && $6=="smooth" && $9=="1032x1032" {
    if ($8=="Dr" || $8=="Dw") access[$7]+=$11;
    if ($8=="D1_misses") d1[$7]=$11;
    if ($8=="LLd_misses") ll[$7]=$11;
    if ($8=="D1_miss_rate") rate[$7]=$11;
  }
  $1==batch && $5=="native" && $6=="smooth" && $9=="1032x1032" && $8=="median_ms" {
    time[$7]=$11;
  }
  END {
    printf "\nsmooth\n";
    for (i=1; i<=2; i++) {
      v=(i==1 ? "baseline" : "optimized");
      printf "  %-9s accesses=%d D1=%d LLd=%d rate=%.2f%% median=%s ms\n",
             v, access[v], d1[v], ll[v], rate[v], time[v];
    }
    printf "  speedup = %.2fx\n", time["baseline"] / time["optimized"];
  }' experiments/results.csv
```

### 只显示 Deriche

```bash
BATCH=benchmark.zwWyb3FT

awk -F, -v batch="$BATCH" '
  $1==batch && $5=="A" && $6=="deriche" && $9=="1024x1032" {
    if ($8=="Dr" || $8=="Dw") access[$7]+=$11;
    if ($8=="D1_misses") d1[$7]=$11;
    if ($8=="LLd_misses") ll[$7]=$11;
    if ($8=="D1_miss_rate") rate[$7]=$11;
  }
  $1==batch && $5=="native" && $6=="deriche" && $9=="1024x1032" && $8=="median_ms" {
    time[$7]=$11;
  }
  END {
    printf "\nderiche\n";
    for (i=1; i<=2; i++) {
      v=(i==1 ? "baseline" : "optimized");
      printf "  %-9s accesses=%d D1=%d LLd=%d rate=%.2f%% median=%s ms\n",
             v, access[v], d1[v], ll[v], rate[v], time[v];
    }
    printf "  speedup = %.2fx\n", time["baseline"] / time["optimized"];
  }' experiments/results.csv
```

## Cache 配置

- **Config A（课程固定）**：D1 = 32 KiB, 8-way, 64 B；LL = 8 MiB, 16-way, 64 B。
  cachegrind：`--D1=32768,8,64 --LL=8388608,16,64`
- **Config B**：Intel Core i7-1165G7，D1 = 48 KiB, 12-way, 64 B；LL（L3）= 12 MiB, 12-way, 64 B。
  cachegrind：`--D1=49152,12,64 --LL=12582912,12,64`

Config B 的来源引用与建模局限见 `experiments/cache_performance_results.md`。
