///|
/// Keep the most connected note at each folder's core, then fill successive
/// sixfold rings. Folder cells follow the canvas aspect ratio.
pub fn global_scene(
  graph : @graph.VaultGraph,
  width : Double,
  height : Double,
  pinned_nodes~ : Map[String, Pin] = Map([]),
) -> Scene {
  let valid = width.is_finite() &&
    height.is_finite() &&
    width >= 120.0 &&
    height >= 100.0 &&
    width <= 1000000.0 &&
    height <= 1000000.0
  let w = if valid { width } else { DEFAULT_CANVAS_WIDTH }
  let h = if valid { height } else { DEFAULT_CANVAS_HEIGHT }
  let sorted = graph.nodes.copy()
  sorted.sort_by((a, b) => {
    if a.folder != b.folder {
      compare_string(a.folder, b.folder)
    } else if a.degree != b.degree {
      b.degree - a.degree
    } else {
      compare_string(a.id, b.id)
    }
  })
  let bodies = []
  let mut groups = 0
  for i, n in sorted {
    if i == 0 || n.folder != sorted[i - 1].folder {
      groups += 1
    }
  }
  if groups == 0 {
    return finish_scene(graph, bodies, w, h, true)
  }
  let columns = (groups.to_double() * w / h)
    .sqrt()
    .round()
    .to_int()
    .max(1)
    .min(groups)
  let rows = (groups + columns - 1) / columns
  let cell_w = w / columns.to_double()
  let cell_h = h / rows.to_double()
  let mut start = 0
  let mut group = 0
  while start < sorted.length() {
    let mut end = start + 1
    while end < sorted.length() && sorted[end].folder == sorted[start].folder {
      end += 1
    }
    let row = group / columns
    let row_size = columns.min(groups - row * columns)
    let cx = w * ((group % columns).to_double() + 0.5) / row_size.to_double()
    let cy = cell_h * (row.to_double() + 0.5)
    let mut rings = 0
    while 1 + 3 * rings * (rings + 1) < end - start {
      rings += 1
    }
    let mut ring = 0
    let mut first = start
    for i = start; i < end; i = i + 1 {
      if i == first + (6 * ring).max(1) {
        ring += 1
        first = i
      }
      let count = (6 * ring).max(1).min(end - first)
      let angle = ring_step(count) * (i - first).to_double() -
        @math.PI / 2.0 +
        ring.to_double() * 0.35
      let scale = 0.36 * ring.to_double() / rings.max(1).to_double()
      let n = sorted[i]
      let d = n.degree.to_double()
      let radius = if n.id == graph.center_id {
        14.0
      } else {
        7.0 + 6.0 * d / (d + 3.0)
      }
      bodies.push(
        body_for(
          n,
          cx + cell_w * scale * @math.cos(angle),
          cy + cell_h * scale * @math.sin(angle),
          radius,
          pinned_nodes,
        ),
      )
    }
    start = end
    group += 1
  }
  finish_scene(graph, bodies, w, h, true)
}

///|
/// Deterministic spring steps, tethered to the folder orbits. Limit pair
/// forces to a neighbourhood so distant clusters remain independent.
fn relax(
  bodies : Array[Body],
  pairs : Array[(Body, Body)],
  w : Double,
  h : Double,
) -> Unit {
  let sweep = bodies.copy()
  for pass = 0; pass < 32; pass = pass + 1 {
    let cooling = 1.0 - pass.to_double() / 40.0
    for b in bodies {
      shift(b, (b.home.x - b.node.x) * 0.085, (b.home.y - b.node.y) * 0.085)
    }
    for pair in pairs {
      let (a, b) = pair
      let dx = b.node.x - a.node.x
      let dy = b.node.y - a.node.y
      let distance = (dx * dx + dy * dy).sqrt()
      if distance > 88.0 {
        let pull = (distance - 88.0) * 0.038 * cooling / distance
        shift(a, dx * pull, dy * pull)
        shift(b, -dx * pull, -dy * pull)
      }
    }
    sweep.sort_by((a, b) => a.node.x.compare(b.node.x))
    for i, a in sweep {
      for j = i + 1; j < sweep.length(); j = j + 1 {
        let b = sweep[j]
        let dx = b.node.x - a.node.x
        if dx > 112.0 {
          break
        }
        let dy = b.node.y - a.node.y
        let distance = (dx * dx + dy * dy).sqrt()
        if distance < 112.0 && distance > 0.001 {
          let push = (112.0 - distance) * 0.075 * cooling / distance
          shift(a, -dx * push, -dy * push)
          shift(b, dx * push, dy * push)
        }
      }
    }
    for b in bodies {
      constrain(b, w, h)
    }
  }
}
