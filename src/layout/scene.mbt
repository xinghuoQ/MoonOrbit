///|
/// A user-fixed `(x, y)` coordinate in canvas space preserved during relayout.
pub(all) struct Pin {
  x : Double
  y : Double
}

///|
/// A positioned node in a unified local or global `Scene`, ready for SVG/Canvas
/// rendering.
#derive(ToJson)
pub struct SceneNode {
  id : String
  title : String
  exists : Bool
  folder : String
  tags : Array[String]
  hop : Int32
  degree : Int32
  in_degree : Int32
  out_degree : Int32
  pinned : Bool
  radius : Double
  mut x : Double
  mut y : Double
}

///|
/// Complete deterministic 2D layout result returned by `local_scene` and
/// `global_scene`.
#derive(ToJson)
pub struct Scene {
  mode : String
  center_id : String
  width : Double
  height : Double
  nodes : Array[SceneNode]
  edges : Array[LayoutEdge]
}

///|
priv struct Body {
  node : SceneNode
  home : Pin
  half_width : Double
}

///|
fn body_for(
  n : @graph.VaultNode,
  x : Double,
  y : Double,
  radius : Double,
  pins : Map[String, Pin],
) -> Body {
  let pin = pins.get(n.id)
  let home = { x, y, }
  let pos = pin.unwrap_or(home)
  let pinned = pin is Some(_) && pos.x.is_finite() && pos.y.is_finite()
  let node : SceneNode = {
    id: n.id,
    title: n.title,
    exists: n.exists,
    folder: n.folder,
    tags: n.tags,
    hop: n.hop,
    degree: n.degree,
    in_degree: n.in_degree,
    out_degree: n.out_degree,
    pinned,
    radius,
    x: if pinned {
      pos.x
    } else {
      x
    },
    y: if pinned {
      pos.y
    } else {
      y
    },
  }
  let label = if n.title == "" { n.id } else { n.title }
  {
    node,
    home,
    half_width: (estimate_label_width(label) / 2.0).max(radius + 4.0) + 4.0,
  }
}

///|
/// Leave space for the dot, pin outline and baseline. Collapse an impossible
/// interval to its midpoint on a very small local canvas.
fn constrain(b : Body, w : Double, h : Double) -> Unit {
  let n = b.node
  let margin = b.half_width.min(w / 2.0)
  n.x = n.x.clamp(min=margin, max=w - margin)
  n.y = n.y.clamp(
    min=(n.radius + 5.0).min(h / 2.0),
    max=(h - n.radius - 24.0).max(h / 2.0),
  )
}

///|
fn shift(b : Body, dx : Double, dy : Double) -> Unit {
  if !b.node.pinned {
    b.node.x += dx
    b.node.y += dy
  }
}

///|
/// Resolve the smaller penetration of the label-and-dot bounding boxes.
/// Pinned nodes have zero mobility, so the other node takes the full step.
fn separate(a : Body, b : Body) -> Unit {
  if a.node.pinned && b.node.pinned {
    return
  }
  let dx = b.node.x - a.node.x
  let dy = b.node.y - a.node.y
  let px = a.half_width + b.half_width - dx.abs()
  let py = a.node.radius + b.node.radius + 28.0 - dy.abs()
  if px <= 0.0 || py <= 0.0 {
    return
  }
  let fraction = if a.node.pinned || b.node.pinned { 1.0 } else { 0.5 }
  if px < py {
    let step = (px + 0.1) * fraction * (if dx < 0.0 { -1.0 } else { 1.0 })
    shift(a, -step, 0.0)
    shift(b, step, 0.0)
  } else {
    let step = (py + 0.1) * fraction * (if dy < 0.0 { -1.0 } else { 1.0 })
    shift(a, 0.0, -step)
    shift(b, 0.0, step)
  }
}

///|
/// Local orbits are left byte-for-byte intact when no visible pin is set.
/// Always derive edge endpoints from final positions, after all constraints.
fn finish_scene(
  graph : @graph.VaultGraph,
  bodies : Array[Body],
  w : Double,
  h : Double,
  global : Bool,
) -> Scene {
  let index : Map[String, Body] = Map([])
  let mut has_pins = false
  for b in bodies {
    index[b.node.id] = b
    if b.node.pinned {
      has_pins = true
    }
  }
  let pairs = graph.edges.map(e => (index[e.source], index[e.target]))
  if global || has_pins {
    for b in bodies {
      constrain(b, w, h)
    }
    if global {
      relax(bodies, pairs, w, h)
    }
    // Sweep along x, skipping every pair beyond the widest label.
    let sweep = bodies.copy()
    for pass = 0; pass < 16; pass = pass + 1 {
      sweep.sort_by((a, b) => a.node.x.compare(b.node.x))
      for i, a in sweep {
        for j = i + 1; j < sweep.length(); j = j + 1 {
          let b = sweep[j]
          if b.node.x - a.node.x > LABEL_MAX_WIDTH + 8.0 {
            break
          }
          separate(a, b)
        }
      }
      for b in bodies {
        constrain(b, w, h)
      }
    }
    clear_conflicts(bodies, w, h)
  }
  let edges : Array[LayoutEdge] = []
  for pair in pairs {
    let (a, b) = pair
    edges.push({
      source: a.node.id,
      target: b.node.id,
      x1: a.node.x,
      y1: a.node.y,
      x2: b.node.x,
      y2: b.node.y,
    })
  }
  {
    mode: if global {
      "global"
    } else {
      "local"
    },
    center_id: graph.center_id,
    width: w,
    height: h,
    nodes: bodies.map(b => b.node),
    edges,
  }
}

///|
/// Position a local 1/2-hop neighborhood around its center note while honoring
/// optional pinned node coordinates and avoiding label collisions.
pub fn local_scene(
  store : @graph.NoteStore,
  graph : @graph.LocalGraph,
  width : Double,
  height : Double,
  pinned_nodes~ : Map[String, Pin] = Map([]),
) -> Scene {
  let layout = compute_layout(graph, width, height)
  let info = store.describe_local(graph)
  let by_id : Map[String, @graph.VaultNode] = Map([])
  for n in info.nodes {
    by_id[n.id] = n
  }
  let bodies = layout.nodes.map(n => {
    body_for(by_id[n.id], n.x, n.y, n.radius, pinned_nodes)
  })
  finish_scene(info, bodies, layout.width, layout.height, false)
}
