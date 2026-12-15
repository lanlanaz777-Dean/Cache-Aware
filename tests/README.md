# 正确性与边界测试

> 当前为测试框架阶段：测试目录与原始参考已就位，具体测试实现由 **温知棉** 负责接入。接入后请在本文件更新运行方式和误差容限。

## 验证对象

| 目标 | 参考/方式 | 要求 |
|---|---|---|
| `rotate` | 课程 `driver` 的内置正确性检查；naive 版本可作逐字节参考 | 输出必须完全一致，源图不得被修改 |
| `smooth` | 课程 `driver` 的内置正确性检查 | 输出必须完全一致，源图不得被修改 |
| Deriche | `tests/reference/deriche_original.c` 的输出 | 在选定误差容限内一致；必须说明容限与数据类型 |

## 约定

- rotate / smooth 使用内置检查，并补充边界尺寸（奇数、分块边界、单行/单列等）。
- Deriche 的参考实现位于 `tests/reference/deriche_original.c`（只读，不要修改）。
- Deriche 可在 `float` / `double` 下比较；若优化中更换了数据类型，必须在报告中说明并给出容限依据。
- 误差容限尚未定稿，由温知棉选定；最终数值与理由需要同时写入 `docs/experiment-protocol.md` / 报告正文。
- 测试失败必须保留失败输出与复现命令；不要只保留通过项。

## 待接入

- [ ] `tests/run.sh` 或等价的测试入口
- [ ] rotate / smooth 边界与源图不变性测试
- [ ] Deriche 与原始实现的输出对比及容限检查
- [ ] 把上述命令接入 `experiments/run.sh` 的完整实验模式
