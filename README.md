# CS2202 Course Project · Cache-Aware Program Optimization

面向 Cache 的程序优化：改写 `rotate`、`smooth` 与 Deriche 的访存顺序和数据布局，在保证正确性的前提下减少 cache miss、缩短运行时间。

- 团队：**milk_dragon**（队号待补）
- 成员：丁胡斌（dhb）、温知棉（wzm）、舒怡轩（syx）
- 当前阶段：**仓库框架**。`src/` 与 `tests/` 已清空，等待重新加入代码；`report.pdf` 与 `slides.pdf` 暂为空占位。

## 成员与分工

| 成员 | 负责内容 |
|---|---|
| 温知棉（wzm） | 规划与实验设计；baseline 手算/cachegrind；优化后测试与正确性验证；Config B；结果图表；每轮“预测 → 结果 → 解释” |
| 舒怡轩（syx） | 优化代码实现；路线图关键决策点与被放弃路径；代码优化 PPT |
| 丁胡斌（dhb） | 仓库框架；一键式 `run.sh`；复现命令与完整数据；README 与报告汇总 |
| 共同 | 关键提示词；敏感性、局限性与超出课程模型范围的现象；最终 PPT 与汇报 |

## 环境

- x86-64 的 WSL2 或 Ubuntu 22.04 / 24.04（Apple Silicon 无法运行 Valgrind 与本项目的计时代码）
- 依赖：`build-essential valgrind git python3 gcc-multilib`
- `experiments/run.sh` 会检测缺失依赖，并在 Debian/Ubuntu 上通过 `apt-get` 自动安装。

## 构建与复现

在 WSL / Ubuntu 的仓库根目录：

```bash
bash experiments/run.sh --quick      # 检查/安装依赖；检测到源码后编译并冒烟检查
bash experiments/run.sh --deps-only  # 只检查/安装依赖
```

当前 `--quick` 会：

- 检查平台、工具链与 `gcc -m32`；
- `src/` 中有源码时，编译并运行 baseline 冒烟检查；`src/` 为空时只完成环境检查；
- 完整实验模式（cachegrind、墙钟计时、Config A/B、写入 `results.csv`）会在优化实现和正确性测试接入后扩展。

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

- 之后的优化源码放入 `src/`，正确性和边界测试放入 `tests/`；两个目录当前均只保留占位文件。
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
- [x] 清空 `src/` 与 `tests/` 的代码（保留目录占位）
- [x] 添加环境检测、依赖自动安装与一键脚本骨架
- [ ] 重新加入 baseline / 优化源码与测试
- [ ] baseline 手算与 cachegrind 实测
- [ ] 至少 4 项优化、至少 3 个类别
- [ ] 正确性测试、Config B、`-O2`/`-O3` 与 `objdump` 分析
- [ ] 完整实验数据、`report.pdf`、`slides.pdf`
