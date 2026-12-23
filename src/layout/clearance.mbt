///|
/// Check only nearby occupied cells. A label pair can span at most 104px.
priv struct Occupied {
  cells : Map[(Int32, Int32), Array[Body]]
}

///|
fn Occupied::insert(self : Occupied, b : Body) -> Unit {
  let key = ((b.node.x / 108.0).to_int(), (b.node.y / 108.0).to_int())
  match self.cells.get(key) {
    Some(cell) => cell.push(b)
    None => self.cells[key] = [b]
  }
}

///|
/// Prefer legible labels, then clear circles. Count overlapping labels so
/// that a crowded viewport can still choose a less obstructed position.
fn Occupied::cost(self : Occupied, b : Body) -> Int32 {
  let col = (b.node.x / 108.0).to_int()
  let row = (b.node.y / 108.0).to_int()
  let mut score = 0
  for x = col - 1; x <= col + 1; x = x + 1 {
    for y = row - 1; y <= row + 1; y = y + 1 {
      guard self.cells.get((x, y)) is Some(cell) else { continue }
      for other in cell {
        let dx = (b.node.x - other.node.x).abs()
        let dy = (b.node.y - other.node.y).abs()
        let radii = b.node.radius + other.node.radius
        if dx >= b.half_width + other.half_width || dy >= radii + 24.0 {
          continue
        }
        if dx * dx + dy * dy < (radii + 2.0) * (radii + 2.0) {
          return 1000000
        }
        let baseline = (b.node.y +
        b.node.radius -
        other.node.y -
        other.node.radius).abs()
        let upper = if b.node.y < other.node.y { b } else { other }
        let lower = if b.node.y < other.node.y { other } else { b }
        if (baseline < 17.0 && dx < b.half_width + other.half_width - 4.0) ||
          (dy < radii + 22.0 && dx < upper.half_width + lower.node.radius) {
          score += 1
        }
      }
    }
  }
  score
}

///|
/// A constrained boundary can trap a node against a pin. Reserve all pins
/// first, then probe nearby concentric rings only for unresolved collisions.
fn clear_conflicts(bodies : Array[Body], w : Double, h : Double) -> Unit {
  let occupied : Occupied = { cells: {}, }
  for b in bodies {
    if b.node.pinned {
      occupied.insert(b)
    }
  }
  let pending = []
  for b in bodies {
    if b.node.pinned {
      continue
    }
    if occupied.cost(b) == 0 {
      occupied.insert(b)
    } else {
      pending.push(b)
    }
  }
  for b in pending {
    let mut best = occupied.cost(b)
    if best > 0 {
      let x = b.node.x
      let y = b.node.y
      let mut best_x = x
      let mut best_y = y
      for ring = 1
          (ring <= 12 || (ring <= 32 && best == 1000000)) && best > 0
          ring = ring + 1 {
        let distance = ring.to_double() * 10.0
        for step = 0; step < 24 && best > 0; step = step + 1 {
          let angle = @math.PI * step.to_double() / 12.0
          b.node.x = x + distance * @math.cos(angle)
          b.node.y = y + distance * @math.sin(angle)
          constrain(b, w, h)
          let score = occupied.cost(b)
          if score < best {
            best = score
            best_x = b.node.x
            best_y = b.node.y
          }
        }
      }
      b.node.x = best_x
      b.node.y = best_y
    }
    occupied.insert(b)
  }
}
