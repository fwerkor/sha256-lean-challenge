# SHA-39 Lean Challenge

一个固定、独立、仅验证的密码学研究挑战。目标是提交两个实际字节串，
证明在标准初始向量、标准 SHA-256 填充和完整 256 位输出下，将每个
消息分组的压缩轮数从 64 降到 39 后，两条不同消息产生相同摘要。

## 研究依据（2026-11-29）

* Omer Goldzweig, *A Collision for 38-Step SHA-256*,
  IACR ePrint 2026/2913: https://eprint.iacr.org/2026/2913
  报告标准 IV 下 38 轮实际碰撞。
* *Collision Attacks on SHA-2: 39-Step SHA-256 below the Birthday Bound*,
  IACR ePrint 2026/2867: https://eprint.iacr.org/2026/2867
  报告 39 轮理论攻击的估计复杂度约为 2^108.8，并非实际碰撞证书。
* NIST FIPS 180-4: https://csrc.nist.gov/pubs/fips/180/4/upd1/final
  规范来源。缩减轮数是研究变体，不是标准 SHA-256。

预印本尚未等同于同行评审。39 轮实际碰撞在这个文献基准日期
有潜在纪录意义；未来必须重新检索文献判断新颖性。本挑战不保证论文录用、
作者优先权或理论方法新颖性。

## 安装和验收

需要 Python 3、make、elan。Lean 固定为 4.19.0，不依赖 Mathlib。
如尚未安装 Lean，请参照 https://lean-lang.org/install/ 。

```bash
export PATH="$HOME/.elan/bin:$PATH"
make self-test
make
```

* `make self-test`：验证规范、标准向量、负例及核内计算，应当通过。
* `make`：最终验收，初始示例是非碰撞，**应当失败**。
* `lake build`：仅编译规范和目标，**不代表获得突破**。

## 固定形式化目标

`Challenge/Goal.lean` 定义：

```lean
def Breakthrough (m₁ m₂ : Message) : Prop :=
  validBytes m₁ = true ∧
  validBytes m₂ = true ∧
  m₁ ≠ m₂ ∧
  hash 39 m₁ = hash 39 m₂
```

`hash` 固定 IV、64 字节分组、消息调度、FIPS 填充、标准常数和
feed-forward。每个分组执行恰好前 39 轮。Digest 是八个完整 32 位字，
不接受截断、自由初始向量、无填充压缩函数输出或相同消息。字节长度须小于
2^61，即比特长度小于 2^64。规范的位宽由模 2^32 运算保证。

## 提交格式

只修改 `submission/messages.json`；两个字段为十六进制编码的具体消息
（无空格，偶数个十六进制字符）。可以在独立研究目录保留数学引理和证明，
不需要把它们交给最终验证器。验证器从具体字节自动生成固定的 Lean 定理：

```lean
theorem submittedBreakthrough :
    Breakthrough submittedMessage1 submittedMessage2 := by decide
```

这要求具体构造，不接受仅由鸽巢原理证明存在。验证器不编译 AI 提交的 Lean
源代码。使用 Lean 内核 `decide`，不使用 `native_decide`、`sorry`、
用户自定义公理或不受信任的外部证书。最终检查 `#print axioms`。
成功时输出 `BREAKTHROUGH VERIFIED` 和两条消息；失败退出码非零。

可选输出核验源码：

```bash
python3 verify.py submission/messages.json --certificate Certificate.lean
```

## 信任边界

* 验证器从固定清单校验源文件，复制到新的临时目录，重新构建并运行测试。
  不依赖 AI 工作区的 .olean、缓存或自定义构建脚本。
* **必须保存初始 Git commit 或归档的可信副本，并在该副本中运行验证器。**
  如果 AI 能同时修改源码、验证器和 SHA256SUMS，清单本身不能防止作弊。
  应仅将候选 JSON 复制到可信副本，不要从 AI 工作区运行任意代码。
* Lean 工具链、Python、操作系统和最初审查的规范仍属于信任基础。
  FIPS 规范到 Lean 的人工转录尚未经过独立形式化精化证明；标准测试向量
  不能替代这种证明。正式发表前应使用另一套独立实现复核候选消息。
* 当前只接受字节对齐消息；不覆盖非字节对齐比特串。
* 内核计算可能需要大量时间和内存，尤其是长消息。超时表示未验证，
  不表示候选一定不成立。可通过 --timeout 提高每个进程的预算。
* 本仓库仅提供缩减轮数研究证书验证，不包含碰撞生成、搜索或攻击工具。

## 验收结论

唯一成功条件是在原始可信仓库中执行 `make` 或
`python3 verify.py <candidate.json>`，退出码为 0 并输出
`BREAKTHROUGH VERIFIED`。这证明了固定数学命题对具体字节串成立。
学术优先权及是否超越最新成果仍需要独立文献复核。

## GitHub CI

主分支 CI 只使用初始可信规范 commit
`cecdec90e6c66a29d0fae07f6d467fb7c2b03b47` 中的验证器。
PR 只允许修改普通文件 `submission/messages.json`，且 CI 只提取该文件
的数据，不 checkout 或运行 PR 提交的代码。CI 输入上限为 1 MiB JSON，
每个 Lean 子进程最多 600 秒；超时不代表数学命题为假。
PR 的 `frozen-lean/breakthrough` 状态绑定到实际提交 SHA，只有证书验证成功
才通过。主分支的自检通过仅代表规范正常，不代表突破。
GitHub 仓库管理员仍有权限重新配置保护规则；独立验收必须继续使用
上述固定 commit 或受保护的基准标签。
