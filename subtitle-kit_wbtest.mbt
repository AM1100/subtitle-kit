///|
test "parse_srt_timestamp valid" {
  assert_eq(parse_srt_timestamp("00:01:23,456"), Some(83456))
  assert_eq(parse_srt_timestamp("00:00:00,000"), Some(0))
  assert_eq(parse_srt_timestamp("01:00:00,000"), Some(3600000))
  assert_eq(parse_srt_timestamp("00:00:01.500"), Some(1500))
  assert_eq(parse_srt_timestamp(" 00:00:02,250 "), Some(2250))
}

///|
test "parse_srt_timestamp invalid" {
  assert_eq(parse_srt_timestamp(""), None)
  assert_eq(parse_srt_timestamp("not a time"), None)
  assert_eq(parse_srt_timestamp("00:00:61,000"), None)
  assert_eq(parse_srt_timestamp("00:00:01,50"), None)
  assert_eq(parse_srt_timestamp("00:00:01"), None)
}

///|
test "format_srt_timestamp" {
  assert_eq(format_srt_timestamp(83456), "00:01:23,456")
  assert_eq(format_srt_timestamp(0), "00:00:00,000")
  assert_eq(format_srt_timestamp(3600000), "01:00:00,000")
  assert_eq(format_srt_timestamp(-100), "00:00:00,000")
}

///|
test "srt timestamp roundtrip" {
  for ms in [0, 1, 999, 1500, 83456, 3599999, 3600000, 86399999] {
    assert_eq(parse_srt_timestamp(format_srt_timestamp(ms)), Some(ms))
  }
}

///|
test "parse_lrc_timestamp" {
  assert_eq(parse_lrc_timestamp("[01:23.45]"), Some(83450))
  assert_eq(parse_lrc_timestamp("[01:23.456]"), Some(83456))
  assert_eq(parse_lrc_timestamp("01:23.45"), Some(83450))
  assert_eq(parse_lrc_timestamp("[00:00.00]"), Some(0))
  assert_eq(parse_lrc_timestamp("[ti:Some Title]"), None)
  assert_eq(parse_lrc_timestamp("[01:99.45]"), None)
  assert_eq(parse_lrc_timestamp("hello"), None)
}

///|
test "format_lrc_timestamp" {
  assert_eq(format_lrc_timestamp(83450), "[01:23.45]")
  assert_eq(format_lrc_timestamp(0), "[00:00.00]")
  assert_eq(format_lrc_timestamp(83456), "[01:23.45]")
}

///|
fn sample_srt() -> String {
  "1\n00:00:01,000 --> 00:00:02,500\nHello, world!\n\n2\n00:00:03,000 --> 00:00:04,000\nSecond line\nstill second\n\n"
}

///|
test "parse_srt" {
  let cues = parse_srt(sample_srt())
  assert_eq(cues.length(), 2)
  assert_eq(cues[0], { start_ms: 1000, end_ms: 2500, text: "Hello, world!", })
  assert_eq(cues[1], {
    start_ms: 3000,
    end_ms: 4000,
    text: "Second line\nstill second",
  })
}

///|
test "parse_srt empty and garbage" {
  assert_eq(parse_srt("").length(), 0)
  assert_eq(parse_srt("no cues here\njust text\n").length(), 0)
}

///|
test "srt roundtrip" {
  assert_eq(format_srt(parse_srt(sample_srt())), sample_srt())
}

///|
test "format_srt" {
  let cues = [{ start_ms: 0, end_ms: 1000, text: "Hi", }]
  assert_eq(format_srt(cues), "1\n00:00:00,000 --> 00:00:01,000\nHi\n\n")
}

///|
test "parse_lrc" {
  let text = "[ti:My Song]\n[ar:Someone]\n[00:01.00]First line\n[00:02.50]Second line\nplain text without tag\n"
  let lines = parse_lrc(text)
  assert_eq(lines.length(), 2)
  assert_eq(lines[0], { time_ms: 1000, text: "First line", })
  assert_eq(lines[1], { time_ms: 2500, text: "Second line", })
}

///|
test "parse_lrc multiple tags one line" {
  let lines = parse_lrc("[00:01.00][00:05.00]Chorus\n")
  assert_eq(lines.length(), 2)
  assert_eq(lines[0].time_ms, 1000)
  assert_eq(lines[1].time_ms, 5000)
  assert_eq(lines[1].text, "Chorus")
}

///|
test "shift_cues positive and negative" {
  let cues = parse_srt(sample_srt())
  let shifted = shift_cues(cues, 500)
  assert_eq(shifted[0].start_ms, 1500)
  assert_eq(shifted[0].end_ms, 3000)
  let back = shift_cues(cues, -1500)
  // Clamped at zero.
  assert_eq(back[0].start_ms, 0)
  assert_eq(back[0].end_ms, 1000)
  assert_eq(back[1].start_ms, 1500)
}

///|
test "shift_cue_seconds fractional and rounding" {
  let cue = { start_ms: 1000, end_ms: 2500, text: "Hello", }
  let s1 = shift_cue_seconds(cue, 1.5)
  assert_eq(s1, { start_ms: 2500, end_ms: 4000, text: "Hello", })
  let s_down = shift_cue_seconds(cue, 0.1234)
  assert_eq(s_down.start_ms, 1123)
  assert_eq(s_down.end_ms, 2623)
  let s_up = shift_cue_seconds(cue, 0.1236)
  assert_eq(s_up.start_ms, 1124)
  assert_eq(s_up.end_ms, 2624)
  let shifted_all = shift_cues_seconds(parse_srt(sample_srt()), 0.5)
  assert_eq(shifted_all[0].start_ms, 1500)
  assert_eq(shifted_all[0].end_ms, 3000)
  assert_eq(shifted_all[1].start_ms, 3500)
  assert_eq(shifted_all[1].end_ms, 4500)
}

///|
test "shift_cues_seconds negative clamps at zero" {
  let cues = parse_srt(sample_srt())
  let shifted = shift_cues_seconds(cues, -1.5)
  assert_eq(shifted[0].start_ms, 0)
  assert_eq(shifted[0].end_ms, 1000)
  assert_eq(shifted[1].start_ms, 1500)
  assert_eq(shifted[1].end_ms, 2500)
  let zeroed = shift_cue_seconds(cues[0], -5.0)
  assert_eq(zeroed.start_ms, 0)
  assert_eq(zeroed.end_ms, 0)
}

///|
test "shift_cues_in_range shifts only matching cues" {
  let cues = [
    { start_ms: 500, end_ms: 900, text: "before", },
    { start_ms: 1500, end_ms: 2500, text: "inside", },
    { start_ms: 4000, end_ms: 5000, text: "after", },
  ]
  let shifted = shift_cues_in_range(cues, 1000, 3000, 500)
  assert_eq(shifted[0], cues[0])
  assert_eq(shifted[1], { start_ms: 2000, end_ms: 3000, text: "inside", })
  assert_eq(shifted[2], cues[2])
  let clamped = shift_cues_in_range(cues, 1000, 3000, -2000)
  assert_eq(clamped[0], cues[0])
  assert_eq(clamped[1], { start_ms: 0, end_ms: 500, text: "inside", })
  assert_eq(clamped[2], cues[2])
}

///|
test "shift_cues_in_range boundaries" {
  let cues = [
    { start_ms: 1000, end_ms: 1500, text: "at start", },
    { start_ms: 3000, end_ms: 3500, text: "at end", },
  ]
  let shifted = shift_cues_in_range(cues, 1000, 3000, 250)
  // range_start is included, range_end is excluded.
  assert_eq(shifted[0], { start_ms: 1250, end_ms: 1750, text: "at start", })
  assert_eq(shifted[1], cues[1])
}

///|
test "shift_cues_seconds and shift_cues_in_range empty" {
  assert_eq(shift_cues_seconds([], 1.5).length(), 0)
  assert_eq(shift_cues_in_range([], 0, 1000, 500).length(), 0)
}

///|
test "shift_lrc clamps at zero" {
  let lines = parse_lrc("[00:01.00]First\n")
  let shifted = shift_lrc(lines, -2000)
  assert_eq(shifted[0].time_ms, 0)
  let shifted2 = shift_lrc(lines, 250)
  assert_eq(shifted2[0].time_ms, 1250)
}

///|
test "validate_cues ok" {
  assert_eq(validate_cues(parse_srt(sample_srt())).length(), 0)
  assert_eq(validate_cues([]).length(), 0)
}

///|
test "validate_cues detects problems" {
  let bad = [
    { start_ms: 0, end_ms: 2000, text: "a", },
    { start_ms: 1500, end_ms: 1500, text: "b", },
  ]
  let issues = validate_cues(bad)
  // Cue 2 has end <= start AND overlaps cue 1.
  assert_eq(issues.length(), 2)
  assert_eq(issues[0].index, 1)
  assert_eq(issues[0].kind, NonPositiveDuration)
  assert_eq(issues[1].index, 1)
  assert_eq(issues[1].kind, Overlap)
}

///|
test "parse_srt_detailed valid file produces zero errors" {
  let res = parse_srt_detailed(sample_srt())
  assert_eq(res.errors.length(), 0)
  assert_eq(res.cues, parse_srt(sample_srt()))
  // Preamble lines before a timing line are still ignored without error.
  let with_preamble = "WEBVTT\n\n1\n00:00:01,000 --> 00:00:02,000\nHi\n"
  let res2 = parse_srt_detailed(with_preamble)
  assert_eq(res2.errors.length(), 0)
  assert_eq(res2.cues.length(), 1)
}

///|
test "parse_srt_detailed bad timestamp reports line number" {
  let text = "1\n00:00:01,000 --> 00:00:02,000\nFirst\n\n2\n00:00:99,000 --> 00:00:05,000\nSkipped\n\n3\n00:00:06,000 --> 00:00:07,000\nThird\n"
  let res = parse_srt_detailed(text)
  assert_eq(res.cues.length(), 2)
  assert_eq(res.cues, parse_srt(text))
  assert_eq(res.errors.length(), 1)
  assert_eq(res.errors[0].line, 6)
  assert_eq(res.errors[0].kind, ParseErrorKind::BadTimestamp)
  assert_true(res.errors[0].message.contains("00:00:99,000"))
}

///|
test "parse_srt_detailed reversed range" {
  let text = "1\n00:00:05,000 --> 00:00:02,000\nBackwards\n"
  let res = parse_srt_detailed(text)
  assert_eq(res.cues.length(), 1)
  assert_eq(res.cues, parse_srt(text))
  assert_eq(res.errors.length(), 1)
  assert_eq(res.errors[0].line, 2)
  assert_eq(res.errors[0].kind, ParseErrorKind::ReversedRange)
  assert_true(res.errors[0].message.contains("00:00:05,000"))
  assert_true(res.errors[0].message.contains("00:00:02,000"))
}

///|
test "parse_srt_detailed bad sequence number" {
  let text = "1\n00:00:01,000 --> 00:00:02,000\nFirst\n\n5\n00:00:03,000 --> 00:00:04,000\nSecond\n"
  let res = parse_srt_detailed(text)
  assert_eq(res.cues.length(), 2)
  assert_eq(res.errors.length(), 1)
  assert_eq(res.errors[0].line, 5)
  assert_eq(res.errors[0].kind, ParseErrorKind::BadSequence)
  assert_true(res.errors[0].message.contains("2"))
  assert_true(res.errors[0].message.contains("5"))
}

///|
test "parse_srt_detailed error messages contain offending text" {
  let text = "9\n00:00:01,000 --> bad_end\nSkip\n\n2\nbad_start --> bad_both\nSkip2\n\n3\n00:00:10,000 --> 00:00:04,500\nRev\n"
  let res = parse_srt_detailed(text)
  assert_eq(res.cues.length(), 1)
  assert_eq(res.errors.length(), 4)
  assert_eq(res.errors[0].kind, ParseErrorKind::BadSequence)
  assert_true(res.errors[0].message.contains("1"))
  assert_true(res.errors[0].message.contains("9"))
  assert_eq(res.errors[1].kind, ParseErrorKind::BadTimestamp)
  assert_true(res.errors[1].message.contains("bad_end"))
  assert_eq(res.errors[2].kind, ParseErrorKind::BadTimestamp)
  assert_true(res.errors[2].message.contains("bad_start"))
  assert_true(res.errors[2].message.contains("bad_both"))
  assert_eq(res.errors[3].kind, ParseErrorKind::ReversedRange)
  assert_true(res.errors[3].message.contains("00:00:10,000"))
  assert_true(res.errors[3].message.contains("00:00:04,500"))
}

///|
test "validate_cues reports ReversedRange for end < start" {
  let cues = [
    { start_ms: 3000, end_ms: 1000, text: "reversed", },
    { start_ms: 4000, end_ms: 4000, text: "zero", },
  ]
  let issues = validate_cues(cues)
  assert_eq(issues.length(), 2)
  assert_eq(issues[0].index, 0)
  assert_eq(issues[0].kind, IssueKind::ReversedRange)
  assert_eq(issues[1].index, 1)
  assert_eq(issues[1].kind, IssueKind::NonPositiveDuration)
}

///|
test "sort_cues stable sort preserves order for equal start times" {
  let cues = [
    { start_ms: 3000, end_ms: 4000, text: "third", },
    { start_ms: 1000, end_ms: 2500, text: "first-a", },
    { start_ms: 2000, end_ms: 2500, text: "second", },
    { start_ms: 1000, end_ms: 1500, text: "first-b", },
    { start_ms: 1000, end_ms: 2000, text: "first-c", },
  ]
  let sorted = sort_cues(cues)
  assert_eq(sorted, [
    { start_ms: 1000, end_ms: 2500, text: "first-a", },
    { start_ms: 1000, end_ms: 1500, text: "first-b", },
    { start_ms: 1000, end_ms: 2000, text: "first-c", },
    { start_ms: 2000, end_ms: 2500, text: "second", },
    { start_ms: 3000, end_ms: 4000, text: "third", },
  ])
  // Input array must not be mutated.
  assert_eq(cues[0].text, "third")
  assert_eq(cues[1].text, "first-a")
}

///|
test "clean_cues trims whitespace and drops empty cues" {
  let cues = [
    { start_ms: 1000, end_ms: 2000, text: "  Hello, world! \t ", },
    { start_ms: 2500, end_ms: 3000, text: "   \t\n  ", },
    { start_ms: 3500, end_ms: 4500, text: "\nLine 1\nLine 2\n", },
    { start_ms: 5000, end_ms: 6000, text: "", },
  ]
  let cleaned = clean_cues(cues)
  assert_eq(cleaned, [
    { start_ms: 1000, end_ms: 2000, text: "Hello, world!", },
    { start_ms: 3500, end_ms: 4500, text: "Line 1\nLine 2", },
  ])
}

///|
test "find_overlaps reports overlapping adjacent pairs" {
  let cues = [
    { start_ms: 0, end_ms: 2000, text: "a", },
    { start_ms: 1500, end_ms: 3500, text: "b", },
    { start_ms: 3500, end_ms: 5000, text: "c", },
    { start_ms: 4200, end_ms: 6000, text: "d", },
  ]
  let overlaps = find_overlaps(cues)
  assert_eq(overlaps, [{ first: 0, second: 1, }, { first: 2, second: 3, }])
}

///|
test "find_overlaps returns empty for non-overlapping cues" {
  assert_eq(find_overlaps([]), [])
  assert_eq(find_overlaps([{ start_ms: 0, end_ms: 1000, text: "only", }]), [])
  let clean = [
    { start_ms: 0, end_ms: 1000, text: "a", },
    { start_ms: 1000, end_ms: 2000, text: "b", },
    { start_ms: 2500, end_ms: 3500, text: "c", },
  ]
  assert_eq(find_overlaps(clean), [])
}

///|
test "sort_cues and clean_cues pipeline on messy input" {
  let messy = [
    { start_ms: 5000, end_ms: 7000, text: "  Closing line  \n", },
    { start_ms: 2000, end_ms: 3500, text: "   ", },
    { start_ms: 1000, end_ms: 2500, text: "\tOpening line ", },
    { start_ms: 2000, end_ms: 4000, text: " Middle line ", },
    { start_ms: 1000, end_ms: 1800, text: "  Simultaneous note  ", },
  ]
  let processed = clean_cues(sort_cues(messy))
  assert_eq(processed, [
    { start_ms: 1000, end_ms: 2500, text: "Opening line", },
    { start_ms: 1000, end_ms: 1800, text: "Simultaneous note", },
    { start_ms: 2000, end_ms: 4000, text: "Middle line", },
    { start_ms: 5000, end_ms: 7000, text: "Closing line", },
  ])
  assert_eq(find_overlaps(processed), [{ first: 0, second: 1, }])
}

///|
test "merge_close_cues merges small gaps with custom separator" {
  let cues = [
    { start_ms: 1000, end_ms: 2000, text: "Hello", },
    { start_ms: 2150, end_ms: 3000, text: "world", },
    { start_ms: 2900, end_ms: 4000, text: "again", },
  ]
  let merged = merge_close_cues(cues, 200, " ")
  assert_eq(merged, [
    { start_ms: 1000, end_ms: 4000, text: "Hello world again", },
  ])
  // Input array must not be mutated.
  assert_eq(cues.length(), 3)
  assert_eq(cues[0].text, "Hello")
}

///|
test "merge_close_cues keeps gaps larger than max_gap_ms separate" {
  let cues = [
    { start_ms: 0, end_ms: 1000, text: "First", },
    { start_ms: 1200, end_ms: 2000, text: "Second", },
    { start_ms: 2501, end_ms: 3500, text: "Third", },
  ]
  let merged = merge_close_cues(cues, 500, "\n")
  assert_eq(merged, [
    { start_ms: 0, end_ms: 2000, text: "First\nSecond", },
    { start_ms: 2501, end_ms: 3500, text: "Third", },
  ])
}

///|
test "merge_close_cues merges chain of three close cues" {
  let cues = [
    { start_ms: 100, end_ms: 500, text: "one", },
    { start_ms: 600, end_ms: 1000, text: "two", },
    { start_ms: 1100, end_ms: 1500, text: "three", },
  ]
  let merged = merge_close_cues(cues, 100, " / ")
  assert_eq(merged, [
    { start_ms: 100, end_ms: 1500, text: "one / two / three", },
  ])
}

///|
test "merge_duplicate_cues merges consecutive duplicate runs" {
  let cues = [
    { start_ms: 0, end_ms: 1000, text: "Intro", },
    { start_ms: 1000, end_ms: 2000, text: "Chorus", },
    { start_ms: 2000, end_ms: 3000, text: "Chorus", },
    { start_ms: 3000, end_ms: 4000, text: "Chorus", },
    { start_ms: 4500, end_ms: 5500, text: "Outro", },
    { start_ms: 6000, end_ms: 7000, text: "Chorus", },
  ]
  let merged = merge_duplicate_cues(cues)
  assert_eq(merged, [
    { start_ms: 0, end_ms: 1000, text: "Intro", },
    { start_ms: 1000, end_ms: 4000, text: "Chorus", },
    { start_ms: 4500, end_ms: 5500, text: "Outro", },
    { start_ms: 6000, end_ms: 7000, text: "Chorus", },
  ])
  // Input array must not be mutated.
  assert_eq(cues.length(), 6)
}

///|
test "merge_close_cues and merge_duplicate_cues handle empty input" {
  assert_eq(merge_close_cues([], 500, " "), [])
  assert_eq(merge_duplicate_cues([]), [])
}
