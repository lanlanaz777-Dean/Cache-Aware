# CS2202 Course Project · Cache-Aware Program Optimization

面向 Cache 的程序优化：改写 `rotate`、`smooth` 与 Deriche 的访存顺序和数据布局，在保证正确性的前提下减少 cache miss、缩短运行时间。

- 团队：**milk_dragon**（队号待补）
- 成员：丁胡斌（dhb）、温知棉（wzm）、舒怡轩（syx）
- 当前阶段：**仓库框架**。已导入 baseline 源码，`report.pdf` 与 `slides.pdf` 暂为空占位。

## 成员与分工

| 成员 | 负责内容 |
|---|---|
| 温知棉（wzm） | 规划与实验设计；baseline 手算/cachegrind；优化后测试与正确性验证；Config B；结果图表；每轮“预测 → 结果 → 解释” |
| 舒怡轩（syx） | 优化代码实现；路线图关键决策点与被放弃路径；代码优化 PPT |
| 丁胡斌（dhb） | 仓库框架；一键式 `run.sh`；复现命令与完整数据；README 与报告汇总 |
| 共同 | 关键提示词；敏感性、局限性与超出课程模型范围的现象；最终 PPT 与汇报 |

`driver.c` 的 `team_t` 只有两个成员字段，因此 `src/perflab/kernels.c` 中填写了 `dhb` 与 `wzm`；第三位成员以本表为准。

## 环境

- x86-64 的 WSL2 或 Ubuntu 22.04 / 24.04（Apple Silicon 无法运行 Valgrind 与本项目的计时代码）
- 依赖：`build-essential valgrind git python3 gcc-multilib`
- `experiments/run.sh` 会检测缺失依赖，并在 Debian/Ubuntu 上通过 `apt-get` 自动安装。

## 构建与复现

在 WSL / Ubuntu 的仓库根目录：

```bash
bash experiments/run.sh --quick      # 检查/安装依赖 + 编译 + baseline 冒烟检查
bash experiments/run.sh --deps-only  # 只检查/安装依赖
```

当前 `--quick` 会：

- 检查平台、工具链与 `gcc -m32`；
- 编译 `src/perflab` baseline 并运行课程驱动的内置检查；
- 编译并试运行 Deriche baseline（MINI 数据集）。

完整实验模式（cachegrind、墙钟计时、Config A/B、写入 `results.csv`）会在优化实现和正确性测试接入后扩展。

## 目录结构

```text
.
├── README.md          # environment, build and reproduction commands
├── src/               # source code
├── tests/             # correctness and edge-case tests
├── experiments/
│   ├── run.sh         # reproduces the main experiments in one command
│   └── results.csv    # raw data
├── report.pdf
└── slides.pdf
```

## 工作约定

- 优化代码写在 `src/perflab/kernels.c` 和 `src/polybench/polybench-c-4.2.1-beta/medley/deriche/deriche.c`；其他课程基础设施不要改动。
- 保留 `naive_rotate` / `naive_smooth` 作为 baseline；`rotate` / `smooth` 是最终评分入口。
- `tests/reference/deriche_original.c` 是 Deriche 原始参考，只读，不要修改。
- 构建产物写入 `build/`，不要提交二进制、`.o` 文件或临时 valgrind 输出。
- `experiments/results.csv` 用于保存原始实验数据；cachegrind miss 与本机墙钟时间分开记录。

当前 `experiments/results.csv` 的字段：

```text
run_id,timestamp,commit,round,config,kernel,variant,metric,size,dtype,value,unit,tool,notes
```

## Cache 配置

- **Config A（课程固定）**：D1 = 32 KiB, 8-way, 64 B；LL = 8 MiB, 16-way, 64 B。
  cachegrind：`--D1=32768,8,64 --LL=8388608,16,64`
- **Config B（候选，待确认）**：Intel Core i7-1165G7，D1 = 48 KiB, 12-way, 64 B；LL（L3）= 12 MiB, 12-way, 64 B。
  cachegrind：`--D1=49152,12,64 --LL=12582912,12,64`

## 当前进度

- [x] 建立课程要求的仓库结构
- [x] 导入 perflab / PolyBench baseline，保留 Deriche 原始参考
- [x] 添加环境检测、依赖自动安装与 baseline 冒烟脚本
- [ ] baseline 手算与 cachegrind 实测
- [ ] 至少 4 项优化、至少 3 个类别
- [ ] 正确性测试、Config B、`-O2`/`-O3` 与 `objdump` 分析
- [ ] 完整实验数据、`report.pdf`、`slides.pdf`
