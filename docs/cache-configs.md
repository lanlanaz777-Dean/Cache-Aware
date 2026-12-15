# Cache 配置

## Config A（课程固定）

来自课程题面 / Lecture 11 的 Intel Core i7 例子：

| 项目 | 容量 | 相联度 | 块大小 |
|---|---:|---:|---:|
| D1 | 32 KiB | 8-way | 64 B |
| LL（L3） | 8 MiB | 16-way | 64 B |

cachegrind 参数：

```text
--D1=32768,8,64 --LL=8388608,16,64
```

## Config B（候选，待确认）

课程要求 Config B 取自公开文档中的真实 CPU 并给出引用。**框架阶段先给出以下候选配置，最终由温知棉确认后定稿**；若更换 CPU，需要同步修改本文件、`experiments/configs/config_b.env`、`results.csv` 的 `config`/`notes` 以及报告。

候选：**Intel Core i7-1165G7（Tiger Lake-UP3）**

| 项目 | 容量 | 相联度 | 块大小 | 来源 |
|---|---:|---:|---:|---|
| L1d | 48 KiB | 12-way | 64 B | WikiChip Tiger Lake cache organization |
| LL（L3） | 12 MiB | 12-way | 64 B | Intel ARK 的 12 MB Smart Cache；WikiChip 的 12-way |

cachegrind 参数：

```text
--D1=49152,12,64 --LL=12582912,12,64
```

组数验算（cachegrind 要求组数为 2 的幂）：

- D1：`49152 / (12 * 64) = 64 = 2^6`
- LL：`12582912 / (12 * 64) = 16384 = 2^14`

建模说明：

- cachegrind 只模拟两级（D1 + LL），因此这里用 L1d 和 L3 建模，没有单独建模该 CPU 的 L2（标称 1.25 MiB）。
- Cache 组数和相联度来自公开资料；课程若要求“引用”，最终报告应直接引用下面的来源，而不是只引用本文件。
- 本机墙钟时间测的是实际运行平台（WSL2 Ubuntu 的 CPU），不是 Config B 模拟的 CPU；两者必须分开汇报。

来源：

- Intel 产品规格：<https://www.intel.com/content/www/us/en/products/sku/208662/intel-core-i71165g7-processor-12m-cache-up-to-4-70-ghz/specifications.html>
- WikiChip Tiger Lake 微架构与 cache 组织：<https://en.wikichip.org/wiki/intel/microarchitectures/tiger_lake>
