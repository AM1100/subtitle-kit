// Learn more about moon.mod configuration:
// https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html
//
// To add a dependency, run this command in your terminal:
//   moon add moonbitlang/x
//
// Or manually declare it in `import`, for example:
// import {
//   "moonbitlang/x@0.4.6",
// }

name = "AM1100/subtitle-kit"

version = "0.2.0"

readme = "README.mbt.md"

repository = "https://github.com/AM1100/subtitle-kit"

license = "MIT"

keywords = [ "subtitle", "srt", "lrc", "parser" ]

preferred_target = "wasm"

description = "A MoonBit library for parsing, formatting, shifting and validating SRT subtitles and LRC lyrics."
