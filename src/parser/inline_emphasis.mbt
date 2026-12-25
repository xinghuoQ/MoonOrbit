///|
/// One matched emphasis pair, referring to the delimiter atom indices that
/// supplied the opening and closing markers.
priv struct CMEmphPair {
  opener_atom : Int32
  closer_atom : Int32
  strong : Bool
}

///|
/// Run the CommonMark emphasis algorithm over the delimiter atoms in one
/// inline sequence.
///
/// Delimiter runs are matched from left to right: each closer searches back
/// for the nearest compatible opener, applies the rule-of-three restriction,
/// uses two markers when both sides have at least two, and removes the
/// delimiters between a matched pair so they cannot participate in a later,
/// crossing match.
fn cm_compute_emphasis(atoms : Array[CMAtom]) -> Array[CMEmphPair] {
  let d_atom : Array[Int32] = []
  let d_marker : Array[Char] = []
  let d_count : Array[Int32] = []
  let d_orig : Array[Int32] = []
  let d_open : Array[Bool] = []
  let d_close : Array[Bool] = []
  let d_dead : Array[Bool] = []
  let mut ai = 0
  while ai < atoms.length() {
    match atoms[ai] {
      CMDelimAtom(marker, count, can_open, can_close) =>
        if can_open || can_close {
          d_atom.push(ai)
          d_marker.push(marker)
          d_count.push(count)
          d_orig.push(count)
          d_open.push(can_open)
          d_close.push(can_close)
          d_dead.push(false)
        }
      _ => ()
    }
    ai += 1
  }
  let pairs : Array[CMEmphPair] = []
  let mut ci = 0
  while ci < d_atom.length() {
    if d_dead[ci] || !d_close[ci] || d_count[ci] == 0 {
      ci += 1
    } else {
      let mut matched = false
      let mut oi = ci - 1
      while oi >= 0 && !matched {
        let compatible = !d_dead[oi] &&
          d_count[oi] > 0 &&
          d_open[oi] &&
          d_marker[oi] == d_marker[ci]
        if !compatible {
          oi -= 1
        } else {
          let opener_count = d_count[oi]
          let closer_count = d_count[ci]
          // Rule of three is defined on the original delimiter-run lengths,
          // not on the markers that remain after an earlier match consumed
          // part of the same run.
          let opener_original = d_orig[oi]
          let closer_original = d_orig[ci]
          let rule_of_three_applies = d_close[oi] || d_open[ci]
          let forbidden = rule_of_three_applies &&
            (opener_original + closer_original) % 3 == 0 &&
            !(opener_original % 3 == 0 && closer_original % 3 == 0)
          if forbidden {
            oi -= 1
          } else {
            let consume = if opener_count >= 2 && closer_count >= 2 {
              2
            } else {
              1
            }
            pairs.push({
              opener_atom: d_atom[oi],
              closer_atom: d_atom[ci],
              strong: consume == 2,
            })
            d_count[oi] = opener_count - consume
            d_count[ci] = closer_count - consume
            let mut between = oi + 1
            while between < ci {
              d_dead[between] = true
              between += 1
            }
            matched = true
          }
        }
      }
      if matched && d_count[ci] > 0 {
        // Retry the same closer against the remaining opener markers.
      } else {
        ci += 1
      }
    }
  }
  pairs
}

///|
/// Convert one atom into a finished inline node.
fn cm_atom_to_inline(atom : CMAtom) -> CMInline {
  match atom {
    CMTextAtom(value) => CMInlineText(value)
    CMCodeAtom(value) => CMInlineCode(value)
    CMRawHtmlAtom(value) => CMInlineRawHtml(value)
    CMSoftBreakAtom => CMInlineSoftBreak
    CMHardBreakAtom => CMInlineHardBreak
    CMDelimAtom(_, _, _, _) => CMInlineText("")
    CMLinkAtom(destination, title, children) =>
      CMInlineLink(destination, title, children)
    CMImageAtom(destination, title, children) =>
      CMInlineImage(destination, title, children)
  }
}

///|
/// Build the inline tree for one level of atoms.
///
/// Matched pairs define nested ranges. Walking the atoms left to right, close
/// events end the innermost span, unmatched marker characters stay as literal
/// text, and open events start new child lists.
fn build_cm_inline(atoms : Array[CMAtom]) -> Array[CMInline] {
  let pairs = cm_compute_emphasis(atoms)
  let atom_count = atoms.length()
  let open_events : Array[Array[Int32]] = []
  let close_events : Array[Array[Int32]] = []
  let used : Array[Int32] = []
  let mut i = 0
  while i < atom_count {
    open_events.push([])
    close_events.push([])
    used.push(0)
    i += 1
  }
  let mut pid = 0
  while pid < pairs.length() {
    let pair = pairs[pid]
    open_events[pair.opener_atom].push(pid)
    close_events[pair.closer_atom].push(pid)
    let amount = if pair.strong { 2 } else { 1 }
    used[pair.opener_atom] = used[pair.opener_atom] + amount
    used[pair.closer_atom] = used[pair.closer_atom] + amount
    pid += 1
  }
  let stack : Array[Array[CMInline]] = [[]]
  let mut ai = 0
  while ai < atom_count {
    match atoms[ai] {
      CMDelimAtom(marker, original, _, _) => {
        let closes = close_events[ai]
        let mut ci = 0
        while ci < closes.length() {
          let pair = pairs[closes[ci]]
          let inner = stack.pop().unwrap()
          let parent = stack[stack.length() - 1]
          if pair.strong {
            parent.push(CMInlineStrong(inner))
          } else {
            parent.push(CMInlineEmph(inner))
          }
          ci += 1
        }
        let leftover = original - used[ai]
        if leftover > 0 {
          let marks = StringBuilder()
          let mut k = 0
          while k < leftover {
            marks.write_char(marker)
            k += 1
          }
          stack[stack.length() - 1].push(CMInlineText(marks.to_string()))
        }
        let opens = open_events[ai]
        let mut oi = 0
        while oi < opens.length() {
          stack.push([])
          oi += 1
        }
      }
      _ => stack[stack.length() - 1].push(cm_atom_to_inline(atoms[ai]))
    }
    ai += 1
  }
  stack[0]
}
