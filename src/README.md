# 源码（baseline）

本目录中的源码来自课程提供的材料，当前均为 **baseline** 状态。

## 目录

- `perflab/`：CS:APP Performance Lab，优化目标为 `rotate` 与 `smooth`。
  - `kernels.c` 是唯一需要优化的工作文件；`naive_rotate` / `naive_smooth` 保留为 baseline，`rotate` / `smooth` 是最终评分入口。
  - 当前 `rotate` 与 `smooth` 仍是 naive 实现，等待舒怡轩接入优化。
- `polybench/polybench-c-4.2.1-beta/`：PolyBench/C 4.2.1-beta，优化目标为 `medley/deriche/deriche.c`。
  - 当前 Deriche 为原始实现；最终的优化版本也写在这个文件（或经团队确认的独立副本），保留 `tests/reference/deriche_original.c` 作为只读参考。

## 课程基础设施

- perflab 的 `driver.c`、`fcyc.c`、`clock.c`、`config.h`、`defs.h` 不做改动。
- PolyBench 的 `utilities/`、`polybench.h` 等不做改动。
- `driver.c` 的 `team_t` 只有两个成员字段；`kernels.c` 中填写了队名 `milk_dragon` 与成员 `dhb`、`wzm`。第三位成员以仓库 README 为准。

## 编译

使用仓库根目录的脚本，避免在源码目录留下二进制：

```bash
bash experiments/run.sh --quick
```

也可以直接使用课程 Makefile（`cd src/perflab && make`），但构建产物会被 `.gitignore` 忽略，请不要提交。
