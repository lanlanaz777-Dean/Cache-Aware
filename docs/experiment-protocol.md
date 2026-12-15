# 实验协议

> 本文件把题面里的实验要求落成团队可执行的约定。最终数值、容限和参数必须在报告中给出，不能只写“见代码”。

## 0. 运行环境记录

每次正式测量前记录：

- CPU 型号、核心数、WSL/Ubuntu 版本与内核版本；
- `gcc --version`、`valgrind --version`；
- 编译选项（baseline / optimized 必须一致，除非该轮优化的自变量就是编译选项）；
- 运行日期、git commit、`run_id`；
- cachegrind 的 Config A / B 参数。

本机墙钟时间测的是实际运行平台，**不是** cachegrind 模拟的 CPU；两者分开汇报。

## 1. Baseline

### 1.1 手算估计

- 在 Config A 下，分别估算 `rotate` 和 Deriche 列向 pass 的 D1 / LL miss。
- 至少两个规模：一个能放进 cache，一个放不进；说明“放得进”指的是哪一级 cache、依据是什么。
- 写出假设（行主序、像素大小、cache line 64 B、数据访问次数等）和推导过程。
- 将估计值与 cachegrind 实测值填入 `experiments/baseline_hand_estimates.csv`，并在报告中对比差异原因。

### 1.2 cachegrind 实测

- Config A：`--D1=32768,8,64 --LL=8388608,16,64`。
- 使用 `--cache-sim=yes`；保留日志与原始输出。
- Deriche 的汇总包含数组初始化，建议用 `cg_annotate` 查看 `kernel_deriche` 行的 D1/LL misses，并在 notes 中注明统计范围。
- rotate / smooth 的 `driver` 会反复计时，不适合直接做 cachegrind；需要接入“单次调用”的测量程序，并在数据中说明是否包含初始化、分配和 dump。
- 同时报告 D1 misses（读/写）与 LL misses（读/写），不要只给总数。
- 注意：`driver` 输出中的 `Baseline CPEs` 来自 `config.h` 的课程标定值，不一定等于本机、当前编译器下的 naive 实测值。汇报某轮优化效果时，应使用同一平台、同一编译选项下的自有 baseline/optimized 对比，不要把 `driver` 的 `Speedup` 直接当作本轮优化收益。

## 2. 优化轮次

至少 4 项优化，至少覆盖 3 个类别。课程给出的方向：

- 列向访问 → 行向访问，或 blocking；
- RGB AoS → 每通道数组（SoA）；
- 融合相邻 pass，减少中间数组流量；
- `double` → `float`（注意精度与容限）；
- padding 避免 2 的幂尺寸下的冲突 miss。

每轮必须：

1. **先预测**：在 `experiments/predictions.md` 写清 miss 会如何变化以及为什么；
2. 实现优化，保留 baseline 可对比；
3. 先做正确性验证，再做性能测量；
4. 记录 cachegrind、墙钟时间（以及必要时的 CPE）；
5. 写“解释”：与预测是否一致，不一致原因是什么；
6. 用 `round=opt-N` 写入 `experiments/results.csv`。

如果某项优化被放弃或使性能变差，也要保留预测、数据与原因。

## 3. 正确性

- `rotate` / `smooth`：使用课程 `driver` 的内置正确性检查；补充奇数尺寸、分块边界、单行/单列等边界测试；确认源图不被改写。
- Deriche：与 `tests/reference/deriche_original.c` 的输出对比。
  - 需要明确数据类型（`float` / `double`）和比较范围（全部输出元素）。
  - 更换数据类型会引入舍入误差，必须选定并说明误差容限（例如绝对/相对误差的形式和数值）；容限不能宽到掩盖算法错误。
  - 最终容限与理由写入报告、`tests/README.md` 或专门的测试说明。
- 每轮优化都要重新验证，不能只在最后测一次。

## 4. 结果汇报

两类结果分开：

| 类别 | 工具/来源 | 记录字段示例 |
|---|---|---|
| cache miss | cachegrind + Config A/B | `metric=D1_misses` 或 `LL_misses`，`config=A/B` |
| 墙钟时间 | 参考平台上的实际计时 | `metric=elapsed_ms`，`config=native` |

墙钟时间建议：

- 同一台机器、同一负载条件下交替运行 baseline / optimized（避免顺序偏差）；
- 固定重复次数和统计方法（例如 11 轮交错，取中位数）；把这个方法写在 notes 和报告中；
- 记录是否包含初始化，是否只计 kernel；
- 不要用 cachegrind 的模拟结果代替墙钟时间。

## 5. 进阶

- `objdump`：对同一份源码分别用 `-O2`、`-O3` 编译，比较内层循环的反汇编，分析自动向量化对内存访问的影响。保留命令、编译选项和关键片段。
- Config B：使用 `experiments/configs/config_b.env` 中的参数重复主实验，检查结论是否改变；在报告中给出 Config B 的 CPU 文档引用。

## 6. 数据与图表

- 原始数据优先写入 `experiments/results.csv`，不要手工改出“更好看”的结果。
- 失败预测、失败运行和被放弃路径都保留。
- 图表由 CSV 生成或可追溯到 CSV；报告里的每个数值都能找到对应的提交、日志或表格行。
- 任何采样、删行或异常值处理都要在 notes / 报告中说明。
