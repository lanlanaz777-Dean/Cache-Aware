# 实验与复现

## 当前文件

| 文件 | 用途 |
|---|---|
| `run.sh` | 一键入口。当前框架阶段支持 `--deps-only` / `--quick`；完整实验模式待接入 |
| `results.csv` | 主实验结果，当前只有表头 |
| `baseline_hand_estimates.csv` | baseline 手算与实测对照，当前只有表头 |
| `predictions.md` | 每轮优化的预测、结果与解释 |
| `configs/config_a.env` | Config A：课程固定配置 |
| `configs/config_b.env` | Config B：候选配置，待负责人确认 |

## results.csv 字段

```text
run_id,timestamp,commit,round,config,kernel,variant,metric,size,dtype,value,unit,tool,notes
```

| 字段 | 含义 |
|---|---|
| `run_id` | 一次实验运行的标识（便于把同一批数据串起来） |
| `timestamp` | 运行时间（ISO 格式，建议带时区） |
| `commit` | 生成该行代码的 git 提交短哈希 |
| `round` | `baseline` / `opt-1` / `opt-2` / …，与 `predictions.md` 对应 |
| `config` | `A` / `B`（cachegrind 配置）或 `native`（本机墙钟时间） |
| `kernel` | `rotate` / `smooth` / `deriche` |
| `variant` | `original` / `optimized`（或有意义的变体名） |
| `metric` | `D1_misses` / `LL_misses` / `elapsed_ms` 等 |
| `size` | 图像边长或 PolyBench 数据集名称（MINI/SMALL/MEDIUM 等） |
| `dtype` | `pixel` / `float` / `double` 等 |
| `value` | 数值 |
| `unit` | `count` / `ms` 等 |
| `tool` | `cachegrind`、本机计时程序等 |
| `notes` | 编译选项、测量范围、是否含初始化、统计方法等 |

规则：

- cachegrind 的 miss 数与本机墙钟时间**分开**记录，不要混成同一个“结果”。
- 每行必须能追溯到具体提交、配置和测量方式；没有数据不要编造。
- 失败或不如预期的结果也要记录，并在 `predictions.md` 中解释。

## cachegrind 命令示例

Config A（值见 `configs/config_a.env`）：

```bash
valgrind --tool=cachegrind --cache-sim=yes \
  --D1=32768,8,64 --LL=8388608,16,64 \
  --log-file=<日志> --cachegrind-out-file=<输出> <被测程序>
```

Config B（候选值见 `configs/config_b.env`）：

```bash
valgrind --tool=cachegrind --cache-sim=yes \
  --D1=49152,12,64 --LL=12582912,12,64 \
  --log-file=<日志> --cachegrind-out-file=<输出> <被测程序>
```

说明：

- Config A 固定为课程给的 Intel Core i7 例子：D1 32 KiB/8-way/64 B，LL 8 MiB/16-way/64 B。
- Config B 的 CPU 来源是 Intel Core i7-1165G7；`configs/config_b.env` 中标为候选，需要温知棉确认并补充引用。
- cachegrind 在被测程序上统计的是 **D1（L1 data）** 与 **LL（last-level）** 两级的 misses；注意程序初始化和输出的开销，必要时用 `cg_annotate` 查看内核行的数据。
- cachegrind 的配置参数要求组数为 2 的幂；候选 Config B 的组数已在 `docs/cache-configs.md` 中验算。

## 复现要求

最终 `experiments/run.sh` 需要能一条命令复现主实验：

1. 检测并自动安装依赖；
2. 编译 baseline 与优化实现；
3. 运行 rotate / smooth 内置检查与 Deriche 正确性检查；
4. 在 Config A（以及 Config B）下用 cachegrind 收集 miss 数；
5. 测量本机墙钟时间，交替运行 baseline / optimized 并取稳健统计量；
6. 写入 `results.csv`，保留日志与失败信息。

> 当前脚本只完成环境检查与 baseline 冒烟；以上完整流程是后续接入目标。
