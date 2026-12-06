///|
/// A single subtitle cue: text shown from `start_ms` to `end_ms`
/// (both in milliseconds).
#derive(Eq, Debug)
pub struct Cue {
  start_ms : Int32
  end_ms : Int32
  text : String
}

///|
/// A single timestamped lyric line parsed from an LRC file.
#derive(Eq, Debug)
pub struct LrcLine {
  time_ms : Int32
  text : String
}

///|
/// The kind of problem found by `validate_cues`.
#derive(Eq, Debug)
pub enum IssueKind {
  NonPositiveDuration
  ReversedRange
  Overlap
}

///|
/// One validation problem. `index` is the position of the offending cue
/// in the array passed to `validate_cues`.
#derive(Eq, Debug)
pub struct ValidationIssue {
  index : Int32
  kind : IssueKind
  message : String
}

///|
/// The kind of error found while parsing an SRT file with `parse_srt_detailed`.
#derive(Eq, Debug)
pub enum ParseErrorKind {
  BadTimestamp
  ReversedRange
  BadSequence
}

///|
/// One error encountered while parsing SRT text. `line` is the 1-based line
/// number in the source text.
#derive(Eq, Debug)
pub struct ParseError {
  line : Int32
  kind : ParseErrorKind
  message : String
}

///|
/// The result of `parse_srt_detailed`: the parsed cues together with any
/// errors encountered while parsing.
#derive(Eq, Debug)
pub struct SrtParseResult {
  cues : Array[Cue]
  errors : Array[ParseError]
}

///|
/// A pair of adjacent cue indices (`first` and `second`) reported by
/// `find_overlaps` when cue `second` starts before cue `first` ends.
#derive(Eq, Debug)
pub struct OverlapPair {
  first : Int32
  second : Int32
}

///|
/// Parse a string of ASCII digits into a non-negative integer.
/// Returns `None` for empty strings or strings containing non-digits.
fn parse_uint(s : String) -> Int32? {
  if s.length() == 0 {
    return None
  }
  let mut acc = 0
  for c in s {
    if c < '0' || c > '9' {
      return None
    }
    acc = acc * 10 + (c.to_int() - '0'.to_int())
  }
  Some(acc)
}

///|
/// Left-pad a non-negative integer with zeros to at least `width` digits.
fn pad(n : Int32, width : Int32) -> String {
  let s = n.to_string()
  let mut out = ""
  let mut missing = width - s.length()
  while missing > 0 {
    out = out + "0"
    missing -= 1
  }
  out + s
}

///|
/// Clamp a millisecond value to be non-negative.
fn clamp_ms(ms : Int32) -> Int32 {
  if ms < 0 {
    0
  } else {
    ms
  }
}

///|
/// Parse an SRT timestamp of the form `HH:MM:SS,mmm`
/// (for example `00:01:23,456`) into milliseconds.
/// A `.` is also accepted instead of `,` before the milliseconds.
/// Returns `None` if the format is invalid.
pub fn parse_srt_timestamp(s : String) -> Int32? {
  let t = s.trim()
  // Split off the fractional part: "," or "." followed by exactly 3 digits.
  let frac_sep = if t.contains(",") {
    ","
  } else if t.contains(".") {
    "."
  } else {
    return None
  }
  let main_frac = t.split(frac_sep).to_array()
  guard main_frac.length() == 2 else { return None }
  let frac_str = main_frac[1].to_owned()
  guard frac_str.length() == 3 else { return None }
  let frac = match parse_uint(frac_str) {
    Some(v) => v
    None => return None
  }
  let hms = main_frac[0].to_owned().split(":").to_array()
  guard hms.length() == 3 else { return None }
  let hours = match parse_uint(hms[0].to_owned()) {
    Some(v) => v
    None => return None
  }
  let minutes = match parse_uint(hms[1].to_owned()) {
    Some(v) => v
    None => return None
  }
  let seconds = match parse_uint(hms[2].to_owned()) {
    Some(v) => v
    None => return None
  }
  guard minutes < 60 && seconds < 60 else { return None }
  Some(((hours * 60 + minutes) * 60 + seconds) * 1000 + frac)
}

///|
/// Format milliseconds as an SRT timestamp `HH:MM:SS,mmm`.
/// Negative values are clamped to zero.
pub fn format_srt_timestamp(ms : Int32) -> String {
  let total = clamp_ms(ms)
  let hours = total / 3600000
  let minutes = total % 3600000 / 60000
  let seconds = total % 60000 / 1000
  let frac = total % 1000
  "\{pad(hours, 2)}:\{pad(minutes, 2)}:\{pad(seconds, 2)},\{pad(frac, 3)}"
}

///|
/// Parse an LRC time tag into milliseconds. Accepts the tag with or
/// without brackets, with a 1-, 2- (centisecond) or 3-digit
/// (millisecond) fraction: `[01:23.45]`, `[01:23.456]`, `01:23.45`.
/// Returns `None` if the format is invalid (for example metadata tags
/// such as `[ti:Title]`).
pub fn parse_lrc_timestamp(s : String) -> Int32? {
  let mut t = s.trim()
  if t.has_prefix("[") {
    t = t[1:].to_owned()
  }
  if t.has_suffix("]") {
    t = t[:t.length() - 1].to_owned()
  }
  let main_frac = t.split(".").to_array()
  guard main_frac.length() == 2 else { return None }
  let frac_str = main_frac[1].to_owned()
  let frac_digits = frac_str.length()
  guard frac_digits == 2 || frac_digits == 3 || frac_digits == 1 else {
    return None
  }
  let frac_raw = match parse_uint(frac_str) {
    Some(v) => v
    None => return None
  }
  let frac = if frac_digits == 3 {
    frac_raw
  } else if frac_digits == 2 {
    frac_raw * 10
  } else {
    frac_raw * 100
  }
  let ms_parts = main_frac[0].to_owned().split(":").to_array()
  guard ms_parts.length() == 2 else { return None }
  let minutes = match parse_uint(ms_parts[0].to_owned()) {
    Some(v) => v
    None => return None
  }
  let seconds = match parse_uint(ms_parts[1].to_owned()) {
    Some(v) => v
    None => return None
  }
  guard seconds < 60 else { return None }
  Some((minutes * 60 + seconds) * 1000 + frac)
}

///|
/// Format milliseconds as an LRC time tag with centisecond precision,
/// for example `[01:23.45]`. Negative values are clamped to zero.
pub fn format_lrc_timestamp(ms : Int32) -> String {
  let total = clamp_ms(ms)
  let minutes = total / 60000
  let seconds = total % 60000 / 1000
  let centis = total % 1000 / 10
  "[\{pad(minutes, 2)}:\{pad(seconds, 2)}.\{pad(centis, 2)}]"
}

///|
/// Parse SRT text into an array of cues and a list of structured parse errors.
/// Produces the exact same cues as `parse_srt`, while additionally recording:
/// - `BadTimestamp` for a timing line whose timestamps fail to parse;
/// - `ReversedRange` for a cue whose `start_ms > end_ms`;
/// - `BadSequence` for a block whose numeric index line does not match the
///   expected 1-based sequence number.
/// Non-numeric lines before a timing line are ignored as preamble, and blocks
/// with an unparseable timing line are skipped.
pub fn parse_srt_detailed(text : String) -> SrtParseResult {
  let cues : Array[Cue] = []
  let errors : Array[ParseError] = []
  let lines = text.split("\n").to_array()
  let mut cur_start : Int32? = None
  let mut cur_end : Int32? = None
  let text_lines : Array[String] = []
  let mut have_timing = false
  let mut expected_seq : Int32 = 1
  let mut pending_index : Int32? = None
  let mut pending_index_line : Int32 = 0
  for idx, raw in lines {
    let line_num : Int32 = idx + 1
    let line = raw.to_owned()
    let trimmed = line.trim()
    if trimmed == "" {
      if have_timing {
        cues.push({
          start_ms: match cur_start {
            Some(v) => v
            None => 0
          },
          end_ms: match cur_end {
            Some(v) => v
            None => 0
          },
          text: text_lines.join("\n"),
        })
        have_timing = false
        cur_start = None
        cur_end = None
        text_lines.clear()
      }
      pending_index = None
      pending_index_line = 0
    } else if trimmed.contains(" --> ") {
      match pending_index {
        Some(actual) => {
          if actual != expected_seq {
            errors.push({
              line: pending_index_line,
              kind: BadSequence,
              message: "line \{pending_index_line}: expected sequence number \{expected_seq}, got \{actual}",
            })
          }
          pending_index = None
          pending_index_line = 0
        }
        None => ()
      }
      expected_seq += 1
      let parts = trimmed.split(" --> ").to_array()
      if parts.length() == 2 {
        let start_str = parts[0].to_owned().trim().to_owned()
        // The end timestamp may carry trailing settings after a space.
        let end_token = parts[1].to_owned().split(" ").to_array()[0].to_owned()
        match (parse_srt_timestamp(start_str), parse_srt_timestamp(end_token)) {
          (Some(st), Some(en)) => {
            if st > en {
              errors.push({
                line: line_num,
                kind: ReversedRange,
                message: "line \{line_num}: start time \{start_str} is after end time \{end_token}",
              })
            }
            cur_start = Some(st)
            cur_end = Some(en)
            have_timing = true
            text_lines.clear()
          }
          (None, None) =>
            errors.push({
              line: line_num,
              kind: BadTimestamp,
              message: "line \{line_num}: invalid timestamps '\{start_str}' and '\{end_token}'",
            })
          (None, Some(_)) =>
            errors.push({
              line: line_num,
              kind: BadTimestamp,
              message: "line \{line_num}: invalid start timestamp '\{start_str}'",
            })
          (Some(_), None) =>
            errors.push({
              line: line_num,
              kind: BadTimestamp,
              message: "line \{line_num}: invalid end timestamp '\{end_token}'",
            })
        }
      } else {
        errors.push({
          line: line_num,
          kind: BadTimestamp,
          message: "line \{line_num}: malformed timing line '\{trimmed}'",
        })
      }
    } else if have_timing {
      text_lines.push(line)
    } else {
      // Numeric index line before a timing line is recorded for sequence checks;
      // non-numeric preamble lines are ignored.
      match parse_uint(trimmed.to_owned()) {
        Some(n) => {
          pending_index = Some(n)
          pending_index_line = line_num
        }
        None => ()
      }
    }
  }
  if have_timing {
    cues.push({
      start_ms: match cur_start {
        Some(v) => v
        None => 0
      },
      end_ms: match cur_end {
        Some(v) => v
        None => 0
      },
      text: text_lines.join("\n"),
    })
  }
  { cues, errors, }
}

///|
/// Parse SRT text into an array of cues. Blocks are separated by blank
/// lines; each block is an optional numeric index line, a timing line
/// `HH:MM:SS,mmm --> HH:MM:SS,mmm`, and one or more text lines
/// (multi-line text is joined with `\n`). Blocks whose timing line
/// cannot be parsed are skipped.
pub fn parse_srt(text : String) -> Array[Cue] {
  parse_srt_detailed(text).cues
}

///|
/// Format cues back into SRT text. Cues are numbered starting from 1
/// and separated by blank lines; the output ends with a blank line.
/// `format_srt(parse_srt(x))` reproduces canonical SRT input.
pub fn format_srt(cues : Array[Cue]) -> String {
  let buf = StringBuilder()
  for i, cue in cues {
    buf.write_string("\{i + 1}\n")
    buf.write_string(format_srt_timestamp(cue.start_ms))
    buf.write_string(" --> ")
    buf.write_string(format_srt_timestamp(cue.end_ms))
    buf.write_string("\n")
    buf.write_string(cue.text)
    buf.write_string("\n\n")
  }
  buf.to_string()
}

///|
/// Parse LRC text into timestamped lines. Lines whose leading tag is
/// not a valid time tag (metadata such as `[ti:...]`, or plain text)
/// are skipped. A line with several time tags produces one entry per
/// tag, all sharing the same text.
pub fn parse_lrc(text : String) -> Array[LrcLine] {
  let result : Array[LrcLine] = []
  let lines = text.split("\n").to_array()
  for raw in lines {
    let mut rest : String = raw.to_owned().trim().to_owned()
    let tags : Array[Int32] = []
    // Consume leading [..] tags while they parse as timestamps.
    while rest.has_prefix("[") {
      let chars = rest.to_array()
      let mut close_idx = -1
      for j, c in chars {
        if c == ']' && close_idx < 0 {
          close_idx = j
        }
      }
      if close_idx < 0 {
        break
      }
      let tag = rest[:close_idx + 1].to_owned()
      match parse_lrc_timestamp(tag) {
        Some(ms) => {
          tags.push(ms)
          rest = rest[close_idx + 1:].to_owned().trim().to_owned()
        }
        None => break
      }
    }
    for ms in tags {
      result.push({ time_ms: ms, text: rest, })
    }
  }
  result
}

///|
/// Shift a single cue by `offset_ms` milliseconds (may be negative).
/// Timestamps are clamped so they never go below zero.
pub fn shift_cue(cue : Cue, offset_ms : Int32) -> Cue {
  {
    start_ms: clamp_ms(cue.start_ms + offset_ms),
    end_ms: clamp_ms(cue.end_ms + offset_ms),
    text: cue.text,
  }
}

///|
/// Shift every cue by `offset_ms` milliseconds (may be negative).
/// Timestamps are clamped so they never go below zero.
pub fn shift_cues(cues : Array[Cue], offset_ms : Int32) -> Array[Cue] {
  cues.map(cue => shift_cue(cue, offset_ms))
}

///|
/// Convert a duration in seconds to milliseconds, rounded to the nearest ms.
fn seconds_to_ms(seconds : Double) -> Int32 {
  (seconds * 1000.0).round().to_int()
}

///|
/// Shift a single cue by `seconds` (fractional and negative values allowed),
/// rounded to the nearest millisecond. Timestamps are clamped so they never
/// go below zero.
pub fn shift_cue_seconds(cue : Cue, seconds : Double) -> Cue {
  shift_cue(cue, seconds_to_ms(seconds))
}

///|
/// Shift every cue by `seconds` (fractional and negative values allowed),
/// rounded to the nearest millisecond. Timestamps are clamped so they never
/// go below zero.
pub fn shift_cues_seconds(cues : Array[Cue], seconds : Double) -> Array[Cue] {
  let offset_ms = seconds_to_ms(seconds)
  cues.map(cue => shift_cue(cue, offset_ms))
}

///|
/// Shift only the cues whose `start_ms` lies in `[range_start_ms, range_end_ms)`
/// by `offset_ms` milliseconds (may be negative). Cues outside the range are
/// returned unchanged. Shifted timestamps are clamped so they never go below zero.
pub fn shift_cues_in_range(
  cues : Array[Cue],
  range_start_ms : Int32,
  range_end_ms : Int32,
  offset_ms : Int32,
) -> Array[Cue] {
  cues.map(cue => {
    if cue.start_ms >= range_start_ms && cue.start_ms < range_end_ms {
      shift_cue(cue, offset_ms)
    } else {
      cue
    }
  })
}

///|
/// Shift every LRC line by `offset_ms` milliseconds (may be negative).
/// Timestamps are clamped so they never go below zero.
pub fn shift_lrc(lines : Array[LrcLine], offset_ms : Int32) -> Array[LrcLine] {
  lines.map(line => {
    time_ms: clamp_ms(line.time_ms + offset_ms),
    text: line.text,
  })
}

///|
/// Validate cues in the given order. Reports:
/// - `NonPositiveDuration` when a cue's `end_ms == start_ms`;
/// - `ReversedRange` when a cue's `end_ms < start_ms`;
/// - `Overlap` when a cue starts before the previous cue ends.
/// Returns an empty array when there are no problems.
pub fn validate_cues(cues : Array[Cue]) -> Array[ValidationIssue] {
  let issues : Array[ValidationIssue] = []
  for i, cue in cues {
    if cue.end_ms < cue.start_ms {
      issues.push({
        index: i,
        kind: ReversedRange,
        message: "cue \{i + 1}: end_ms (\{cue.end_ms}) < start_ms (\{cue.start_ms})",
      })
    } else if cue.end_ms == cue.start_ms {
      issues.push({
        index: i,
        kind: NonPositiveDuration,
        message: "cue \{i + 1}: end_ms (\{cue.end_ms}) <= start_ms (\{cue.start_ms})",
      })
    }
    if i > 0 {
      let prev = cues[i - 1]
      if cue.start_ms < prev.end_ms {
        issues.push({
          index: i,
          kind: Overlap,
          message: "cue \{i + 1}: start_ms (\{cue.start_ms}) overlaps previous cue ending at \{prev.end_ms}",
        })
      }
    }
  }
  issues
}

///|
/// Return a new array of cues stably sorted by `start_ms` ascending.
/// Cues with equal `start_ms` keep their original relative order.
/// Does not mutate the input array.
pub fn sort_cues(cues : Array[Cue]) -> Array[Cue] {
  let indexed : Array[(Int32, Cue)] = []
  for i, cue in cues {
    indexed.push((i, cue))
  }
  indexed.sort_by((a, b) => {
    let cmp = a.1.start_ms.compare(b.1.start_ms)
    if cmp != 0 {
      cmp
    } else {
      a.0.compare(b.0)
    }
  })
  indexed.map(pair => pair.1)
}

///|
/// Trim leading and trailing whitespace from each cue's text and drop any
/// cues whose text becomes empty after trimming. Remaining cues keep their
/// original order and timestamps.
pub fn clean_cues(cues : Array[Cue]) -> Array[Cue] {
  let cleaned : Array[Cue] = []
  for cue in cues {
    let text = cue.text.trim().to_owned()
    if text != "" {
      cleaned.push({ start_ms: cue.start_ms, end_ms: cue.end_ms, text, })
    }
  }
  cleaned
}

///|
/// Find adjacent overlapping cue pairs in `cues`. For each `i > 0` where
/// `cues[i].start_ms < cues[i - 1].end_ms`, reports `{ first: i - 1, second: i }`
/// as indices into the input array.
///
/// The input is expected to be sorted by start time; call `sort_cues` first
/// if the cues may be out of order.
pub fn find_overlaps(cues : Array[Cue]) -> Array[OverlapPair] {
  let overlaps : Array[OverlapPair] = []
  for i = 1; i < cues.length(); i = i + 1 {
    if cues[i].start_ms < cues[i - 1].end_ms {
      overlaps.push({ first: i - 1, second: i, })
    }
  }
  overlaps
}

///|
/// Walk `cues` in array order and merge a cue into the current group whenever
/// the gap between the previous cue's `end_ms` and this cue's `start_ms` is
/// `<= max_gap_ms` (a negative gap, i.e. an overlap, also counts as mergeable).
/// Each merged cue spans from the first cue's `start_ms` to the last cue's
/// `end_ms`, with cue texts joined by `separator`. Cues with a gap greater than
/// `max_gap_ms` start a new group.
///
/// The input is expected to be sorted by start time; call `sort_cues` first
/// if unsure. Does not mutate the input array.
pub fn merge_close_cues(
  cues : Array[Cue],
  max_gap_ms : Int32,
  separator : String,
) -> Array[Cue] {
  if cues.length() == 0 {
    return []
  }
  let merged : Array[Cue] = []
  let mut cur_start = cues[0].start_ms
  let mut cur_end = cues[0].end_ms
  let texts : Array[String] = [cues[0].text]
  for i = 1; i < cues.length(); i = i + 1 {
    let cue = cues[i]
    if cue.start_ms - cur_end <= max_gap_ms {
      cur_end = cue.end_ms
      texts.push(cue.text)
    } else {
      merged.push({
        start_ms: cur_start,
        end_ms: cur_end,
        text: texts.join(separator),
      })
      cur_start = cue.start_ms
      cur_end = cue.end_ms
      texts.clear()
      texts.push(cue.text)
    }
  }
  merged.push({
    start_ms: cur_start,
    end_ms: cur_end,
    text: texts.join(separator),
  })
  merged
}

///|
/// Merge runs of consecutive cues in `cues` whose `text` is exactly equal into
/// a single cue spanning from the first cue's `start_ms` to the last cue's
/// `end_ms`, keeping that text. Non-duplicate neighbors remain separate.
/// Operates in array order and does not mutate the input array.
pub fn merge_duplicate_cues(cues : Array[Cue]) -> Array[Cue] {
  if cues.length() == 0 {
    return []
  }
  let merged : Array[Cue] = []
  let mut cur_start = cues[0].start_ms
  let mut cur_end = cues[0].end_ms
  let mut cur_text = cues[0].text
  for i = 1; i < cues.length(); i = i + 1 {
    let cue = cues[i]
    if cue.text == cur_text {
      cur_end = cue.end_ms
    } else {
      merged.push({ start_ms: cur_start, end_ms: cur_end, text: cur_text, })
      cur_start = cue.start_ms
      cur_end = cue.end_ms
      cur_text = cue.text
    }
  }
  merged.push({ start_ms: cur_start, end_ms: cur_end, text: cur_text, })
  merged
}
