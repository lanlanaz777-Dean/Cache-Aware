# `-O2` 与 `-O3` 内层循环对比（`objdump`）

> 这是进阶分析记录，主实验的 miss 数与墙钟时间均在 `-O2` 下取得（见 `experiments/cache_performance_results.md`）。本节没有重新测 `-O3` 的缓存 miss 或时间。

复现：

```bash
bash experiments/run_objdump_analysis.sh
```

脚本使用 GCC 13.3.0、x86-64、未指定 `-march`（因此自动向量化最多使用 SSE2 的 16 字节向量），把两个版本的目标文件写到 `build/objdump/`，再用 `objdump -d -Mintel` 和 `-fopt-info-vec-all` 检查。

## 结果摘要

| 代码 | 编译选项 | 打包 SSE 指令数 | GCC 报告向量化的循环/基本块（去重后） |
|---|---|---:|---:|
| `src/perflab/kernels.c` | `-O2` | 0 | 0 |
| `src/perflab/kernels.c` | `-O3` | 0 | 0 |
| Deriche 编译单元（打包指令只统计 `kernel_deriche`） | `-O2` | 124 | 4 条（含初始化/注册） |
| Deriche 编译单元（打包指令只统计 `kernel_deriche`） | `-O3` | 699 | 15 条（含同一循环的版本化，及 baseline/初始化代码） |

“打包 SSE 指令”统计的是 `movaps/movups/movdqa/movdqu/mulps/addps/subps/shufps/unpcklps/unpckhps`，不把标量 `movss/mulss/addss` 算入。

## Perflab：`-O3` 没有带来向量化

`rotate` 的块内转置写入和 `smooth` 的 3×3 滑动求和，在 `-O2` 与 `-O3` 下都没有被 GCC 向量化：

- 两个选项下 `perflab` 的 `optimized` 向量化报告数均为 **0**；
- 目标文件中的打包 SSE 指令数均为 **0**。

GCC 的诊断说明了原因，例如：

- `naive_rotate` / `rotate` 的逐像素赋值同时含源、目的访存，报告为 `more than one data ref in stmt`；
- 分块循环和边界判断使循环被报告为 `multiple nested loops` 或 `control flow in loop`；
- `pixel` 是 6 字节 AoS（RGB 三个 `unsigned short`），无法把连续 4 个像素自然映射到 16 字节向量；`rotate` 的目标地址还是非连续的。

因此，`-O3` 对这两个 kernel 只能改变标量调度、展开等，不会自动把 6 字节像素访问变成宽向量访存；这也解释了为什么这里的性能收益来自访存顺序/分块和滑动复用，而不是自动向量化。

## Deriche：`-O3` 明显增加向量化

Deriche 的优化版使用 `float`（4 字节）数组，并按 16 行 / 32 列分组，组内 lane 连续，具备打包条件。

- `-O2`：报告 4 条优化信息，`kernel_deriche` 内有 **124** 条打包 SSE 指令；报告显示第一遍正向/反向计算的内层 lane 循环被 16 字节向量化（源码约第 97、109 行）。
- `-O3`：报告 15 条去重后的优化信息（含 `loop versioned for vectorization because of possible aliasing`），`kernel_deriche` 内打包 SSE 指令增至 **699** 条。报告中可见第二遍列方向分组的 lane 循环（约第 148、161 行）、输入转置/装载循环（约第 93 行）以及第一遍反向 lane 循环（第 109 行）等；另有 `init_array`、注册代码和 naive baseline 的合并循环（第 36、253、285、302 行）被向量化。

O3 的一个示例片段（`objdump -d -Mintel kernel_deriche`）：

```text
542: 0f 59 f7             mulps  xmm6,xmm7
545: 44 0f 28 4c 24 50    movaps xmm9,XMMWORD PTR [rsp+0x50]
54b: 45 0f 59 c5          mulps  xmm8,xmm13
555: 0f 28 04 24          movaps xmm0,XMMWORD PTR [rsp]
```

## 对访存的影响

- 16 字节向量一次处理 4 个 float；在 `float` 连续数组上，它能把 4 条标量 load/store 合并为一条宽访存，减少加载/存储指令数和循环开销，并可能提高内存级并行度。
- 但缓存行仍按 64 B 传送；向量化通常不会减少某个数组首次装入或重复装入的 cache line 数。它主要影响每行指令的访存宽度、寄存器压力和对齐/别名检查，而不是直接减少 compulsory miss。
- O3 为存在潜在别名的循环生成了版本化（运行时检查起止地址）。这会增加代码体积和分支；如果运行数据使别名检查失败，会回退到标量路径。
- Perflab 的 6 B AoS 布局则无法从 O2→O3 中获得这种打包收益，说明数据布局对自动向量化同样关键。

由于本次没有在 `-O3` 下重跑 cachegrind 和墙钟计时，不能仅凭指令数断言 O3 一定更快；主实验的 miss/时间结论仍以 `-O2` 数据为准。
