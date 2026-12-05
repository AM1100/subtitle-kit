# subtitle-kit

一个用 [MoonBit](https://www.moonbitlang.cn/) 编写的字幕 / 歌词文本处理工具库。
把 SRT 字幕和 LRC 歌词里最常见的活儿——解析时间戳、解析/生成字幕文本、整体时间平移、合法性校验——做成一组简单、可靠、无第三方依赖的函数。

> 2026 MoonBit 黑客松 12 月赛参赛项目。方向：数据处理 / 工具库 / 内容处理。

## 功能

- **时间戳**（内部统一用毫秒 `Int` 表示）
  - SRT 时间格式 `00:01:23,456` 的解析（`parse_srt_timestamp`）与格式化（`format_srt_timestamp`）
  - LRC 时间标签 `[01:23.45]`（厘秒）/ `[01:23.456]`（毫秒）的解析（`parse_lrc_timestamp`）与格式化（`format_lrc_timestamp`）
  - 非法格式返回 `None`，不会 panic
- **SRT 解析与生成**
  - `parse_srt`：SRT 文本 → `Cue` 数组（支持多行文本、缺少序号行的块；坏块自动跳过）
  - `format_srt`：`Cue` 数组 → SRT 文本；对规范输入满足往返一致 `format_srt(parse_srt(x)) == x`
- **LRC 解析**
  - `parse_lrc`：LRC 文本 → 带时间戳的行列表；自动跳过 `[ti:...]` 等元数据标签和无标签行；一行多标签会展开为多行
- **整体时间平移**
  - `shift_cues` / `shift_cue` / `shift_lrc`：参数为毫秒，可正可负，结果钳制为不小于 0
- **校验**
  - `validate_cues`：检测 `end_ms <= start_ms`（`NonPositiveDuration`）和与上一条时间重叠（`Overlap`），返回带序号和说明的问题列表

## 数据结构

```moonbit nocheck
///|
pub struct Cue {
  start_ms : Int32 // 开始时间（毫秒）
  end_ms : Int32 // 结束时间（毫秒）
  text : String // 字幕文本（可含换行）
}

///|
pub struct LrcLine {
  time_ms : Int32 // 该行歌词的时间（毫秒）
  text : String
}
```

## 快速开始

需要先安装 MoonBit 工具链（本项目使用 moon 0.1.20261126 开发）。

```bash
# 构建
moon build

# 运行全部单元测试（16 个）
moon test

# 静态检查
moon check

# 运行示例：解析一段内置 SRT，平移 +1500ms 后输出，并演示 LRC 解析
moon run cmd/main
```

## 示例

`moon run cmd/main` 的实际输出：

```text
Parsed 2 cues from the sample SRT.
Validation issues: 0
--- Shifted by +1500 ms ---
1
00:00:02,500 --> 00:00:04,000
Hello, world!

2
00:00:04,500 --> 00:00:05,500
This is subtitle-kit.


--- LRC lines ---
[00:01.00] First lyric line (1000 ms)
[00:02.50] Second lyric line (2500 ms)
```

在代码中使用（`@lib` 换成你在 `moon.pkg` 中为本包声明的别名）：

```moonbit nocheck
///|
let cues = @lib.parse_srt("1\n00:00:01,000 --> 00:00:02,500\nHello!\n\n")

///|
let shifted = @lib.shift_cues(cues, 500) // 整体后移 500ms

///|
let issues = @lib.validate_cues(shifted) // 校验，返回问题列表

///|
let srt_text = @lib.format_srt(shifted) // 生成 SRT 文本

///|
let lines = @lib.parse_lrc("[00:01.00]First lyric line\n")
```

## 目录结构

```text
subtitle-kit/
├── moon.mod                  # 模块元信息
├── moon.pkg                  # 根包（库本体）配置
├── subtitle-kit.mbt          # 库实现：时间戳 / SRT / LRC / 平移 / 校验
├── subtitle-kit_wbtest.mbt   # 单元测试（16 个，覆盖全部功能）
├── subtitle-kit_test.mbt     # 黑盒测试文件（模板占位）
├── pkg.generated.mbti        # moon info 生成的公开接口
├── cmd/
│   └── main/
│       ├── moon.pkg
│       └── main.mbt          # 可运行示例
├── README.md                 # 本文件（指向 README.mbt.md 的符号链接，moon 模板生成）
├── README.mbt.md             # 本文件本体 / moon 包文档入口
└── LICENSE                   # MIT 许可证
```

## 测试

`moon test`：**Total tests: 16, passed: 16, failed: 0.**

测试覆盖：SRT/LRC 时间戳解析与格式化、时间戳往返一致性、SRT 解析与往返一致性、
LRC 元数据跳过与多标签展开、正/负平移与 0 钳制、重叠与非法时长校验。

## 许可证

MIT License，见 [LICENSE](LICENSE) 文件。
