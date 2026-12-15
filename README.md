# Cache-Aware · CS2202 课程项目 P2

面向 Cache 的程序优化：改写 `rotate`、`smooth` 与 Deriche 的访存顺序和数据布局，在保证正确性的前提下减少 cache miss、缩短运行时间。

- 队伍：**milk_dragon**（队号待补）
- 新仓库：<https://github.com/lanlanaz777-Dean/Cache-Aware>
- 当前阶段：**仓库框架**（2026-12-15）。baseline 源码、目录、文档模板和工具链冒烟脚本已就绪；优化实现、正式实验数据、报告正文与 slides 仍需按分工完成。

> 本仓库当前的必要内容以 `docs/plan.md` 和 `docs/reference/CS2202-Project-Plan.pdf` 为准。不要把框架阶段的 baseline 冒烟结果当作最终实验数据。

## 成员与分工

| 成员 | 仓库内标识 | 负责内容 |
|---|---|---|
| 温知棉 | `wzm` | 项目规划与实验设计；baseline 手算与 cachegrind 测量；优化后测试；正确性验证；Config B；结果图表；每轮“预测 → 结果 → 解释”；数据结果 PPT |
| 舒怡轩 | `syx` | 优化代码实现；项目路线图中的关键决策点与被放弃路径；代码优化 PPT |
| 丁胡斌 | `dhb` | 仓库框架；一键式 `run.sh`；复现命令与完整数据；README 与报告（“关键提示词”和其他成员负责部分除外） |
| 共同 | — | 关键提示词；敏感性分析、局限性、超出课程模型范围的现象；最终 PPT 与汇报 |

`driver.c` 的 `team_t` 只有两个成员字段，因此 `src/perflab/kernels.c` 中填写了 `dhb` 与 `wzm`；第三位成员以本表和 `docs/plan.md` 为准。

## 任务清单

1. **Baseline**：在 Config A 下手算估算 rotate 与 Deriche 列向 pass 的 miss，并用 cachegrind 实测对比；至少使用一个能放进 cache 的规模和一个放不进的规模。
2. **代码优化**：至少 4 项优化，覆盖至少 3 个类别（列向/分块、AoS→SoA、pass 融合、`double`→`float`、padding 等）；每项先写预测，再测量。
3. **再次测试**：对每轮优化重新测量并保留完整数据。
4. **正确性验证**：rotate / smooth 使用内置检查；Deriche 与原始实现对比，并说明所选误差容限（更换数据类型会引入误差）。
5. **进阶**：用 `objdump` 对比 `-O2` 与 `-O3` 内层循环，分析自动向量化；在 Config B 下重复主实验。
6. **结果报告**：cachegrind miss 次数与本机墙钟时间分开汇报，并解释二者不一致的原因。

## 环境

- x86-64 的 WSL2 或 Ubuntu 22.04 / 24.04（Apple Silicon 无法运行 Valgrind / 本项目的计时代码）
- 依赖：`build-essential valgrind git python3 gcc-multilib`
- 脚本会检测缺失依赖，并在 Debian/Ubuntu 上通过 `apt-get` 自动安装；安装时可能需要 sudo 密码或联网。

## 快速开始

在 WSL / Ubuntu 的仓库根目录：

```bash
bash experiments/run.sh --quick     # 检查/安装依赖 + 编译 + baseline 冒烟检查
bash experiments/run.sh --deps-only # 只检查/安装依赖
make quick                          # 等价于 --quick
```

当前 `--quick` 会完成：

- 检查平台、工具链与 `gcc -m32` 的可用性；
- 编译 `src/perflab` baseline 并运行课程驱动的内置检查；
- 编译并试运行 Deriche baseline（MINI 数据集）。

完整实验模式（cachegrind、墙钟计时、Config A/B、写入 `experiments/results.csv`）会在优化实现和正确性测试接入后扩展；目前不要把该入口误当作最终的一键复现实验。

## 目录结构

```text
.
├── README.md
├── run.sh                     # 便捷入口，转发到 experiments/run.sh
├── Makefile                   # quick / deps / clean
├── src/
│   ├── perflab/               # CS:APP Performance Lab（课程 baseline）
│   │   └── kernels.c          # 舒怡轩修改 rotate / smooth 的位置
│   └── polybench/             # PolyBench/C 4.2.1-beta（课程 baseline）
│       └── polybench-c-4.2.1-beta/medley/deriche/deriche.c  # 舒怡轩修改 Deriche 的位置
├── tests/
│   ├── README.md              # 正确性测试约定与待填项
│   └── reference/
│       └── deriche_original.c # Deriche 原始实现，只读参考
├── experiments/
│   ├── run.sh                 # 一键脚本（当前为框架冒烟版本）
│   ├── results.csv            # 主实验结果（当前只有表头）
│   ├── baseline_hand_estimates.csv
│   ├── predictions.md         # 每轮“预测 → 结果 → 解释”模板
│   ├── README.md
│   └── configs/               # Config A / B 的 cachegrind 参数与来源
├── docs/
│   ├── plan.md                # 分工、里程碑与提交前检查清单
│   ├── cache-configs.md
│   ├── experiment-protocol.md
│   ├── roadmap.md             # 路线图 / 关键决策 / 被放弃路径模板
│   ├── key-prompts.md         # 5–10 条关键提示词模板
│   ├── contribution.md        # 贡献声明模板
│   └── reference/             # 课程题面、入门指南、计划表
├── report/
│   ├── README.md
│   └── report.md              # 报告骨架（最终导出 report.pdf）
└── slides/
    └── slides.md              # 8 分钟汇报提纲（最终导出 slides.pdf）
```

## 工作约定

### 代码

- `src/perflab/kernels.c`、`src/polybench/polybench-c-4.2.1-beta/medley/deriche/deriche.c` 是优化工作文件；其他课程文件（`driver.c`、`fcyc.c`、`clock.c`、`config.h`、`defs.h`、`polybench.c` 等）不要改动。
- 保留 `naive_rotate` / `naive_smooth` 作为 baseline；`rotate` / `smooth` 是最终评分入口。
- `tests/reference/deriche_original.c` 是原始参考，不要修改；它同时是 Deriche 正确性对比和 baseline 的来源。
- 构建产物写入 `build/`，由 `.gitignore` 忽略；不要把二进制、`.o`、临时 cachegrind 输出提交进仓库。
- 每项优化在改代码前先写 `experiments/predictions.md`，改完立即验证正确性并测量。

### 数据

- `experiments/results.csv` 的字段为：
  `run_id,timestamp,commit,round,config,kernel,variant,metric,size,dtype,value,unit,tool,notes`
- `round` 使用 `baseline` 或 `opt-1`、`opt-2`……，与 `experiments/predictions.md` 的编号对应。
- `experiments/baseline_hand_estimates.csv` 记录手算估计与实测结果；数值缺失时留空，不要编造。
- 所有图表和报告结论必须能追溯到 CSV / 日志 / 代码提交；失败预测也要保留。
- 参数来源、cache 配置和误差容限都必须写进 `docs/` 与最终报告。

### 文档与交付物

- `report/report.md` 给出最终报告的必需章节与占位；最终需要生成根目录 `report.pdf`。
- `slides/slides.md` 是 8 分钟汇报提纲；最终需要生成根目录 `slides.pdf`。
- 贡献声明、路线图和 5–10 条关键提示词分别见 `docs/contribution.md`、`docs/roadmap.md`、`docs/key-prompts.md`。
- 学期末的正式提交目录以课程题面为准：`README.md`、`src/`、`tests/`、`experiments/`、`report.pdf`、`slides.pdf`。

## 当前进度

- [x] 建立新仓库框架与目录约定
- [x] 导入 perflab / PolyBench baseline，保留 Deriche 原始参考
- [x] 导入课程题面、P2 入门指南与本项目计划表
- [x] 配置 A / 候选配置 B 的参数文件
- [x] 环境检查、自动安装依赖与 baseline 冒烟脚本
- [ ] baseline 手算与 cachegrind 实测
- [ ] 至少 4 项优化与预测记录
- [ ] rotate / smooth / Deriche 正确性测试
- [ ] Config B 重复实验、`-O2` vs `-O3`/`objdump`
- [ ] 完整实验数据、报告、slides
