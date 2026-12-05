///|
/// Runnable example for subtitle-kit.
///
/// Run with `moon run cmd/main` from the project root.
/// It parses a small built-in SRT snippet, validates it, shifts all
/// cues by +1500 ms, and prints the result as SRT. It also parses a
/// tiny LRC snippet and prints the timestamped lines.
fn main {
  let srt = "1\n00:00:01,000 --> 00:00:02,500\nHello, world!\n\n2\n00:00:03,000 --> 00:00:04,000\nThis is subtitle-kit.\n\n"
  let cues = @lib.parse_srt(srt)
  println("Parsed \{cues.length()} cues from the sample SRT.")
  let issues = @lib.validate_cues(cues)
  println("Validation issues: \{issues.length()}")
  println("--- Shifted by +1500 ms ---")
  let shifted = @lib.shift_cues(cues, 1500)
  println(@lib.format_srt(shifted))
  let lrc = "[ti:Demo]\n[00:01.00]First lyric line\n[00:02.50]Second lyric line\n"
  let lines = @lib.parse_lrc(lrc)
  println("--- LRC lines ---")
  for line in lines {
    println(
      "\{@lib.format_lrc_timestamp(line.time_ms)} \{line.text} (\{line.time_ms} ms)",
    )
  }
}
