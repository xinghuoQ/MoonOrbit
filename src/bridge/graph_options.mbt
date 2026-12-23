///|
priv struct GraphOptions {
  global : Bool
  include_orphans : Bool
  include_unresolved : Bool
}

///|
fn graph_flag(
  request : Map[String, Json],
  name : String,
) -> Result[Bool, String] {
  match request.get(name) {
    None | Some(True) => Ok(true)
    Some(False) => Ok(false)
    _ => Err("field \"" + name + "\" must be a boolean")
  }
}

///|
fn graph_options(request : Map[String, Json]) -> Result[GraphOptions, String] {
  let global = match optional_string(request, "graph_mode", "local") {
    Ok("global") => true
    Ok("local") => false
    _ => return Err("graph_mode must be local or global")
  }
  let include_orphans = match graph_flag(request, "include_orphans") {
    Ok(flag) => flag
    Err(message) => return Err(message)
  }
  let include_unresolved = match graph_flag(request, "include_unresolved") {
    Ok(flag) => flag
    Err(message) => return Err(message)
  }
  Ok({ global, include_orphans, include_unresolved, })
}

///|
/// Discard stale ids before validating coordinates: a saved point can outlive
/// the note or disappear temporarily when the graph filters change.
fn decode_pins(
  request : Map[String, Json],
  ids : Array[String],
) -> Result[Map[String, @layout.Pin], String] {
  let visible : Map[String, Bool] = Map([])
  for id in ids {
    visible[id] = true
  }
  let pins : Map[String, @layout.Pin] = Map([])
  match request.get("pinned_nodes") {
    None => ()
    Some(Array(items)) =>
      for item in items {
        guard item is Object(obj) else {
          return Err("pinned_nodes entries must be objects")
        }
        guard obj.get("id") is Some(String(id)) else {
          return Err("pinned_nodes requires a string id")
        }
        if !visible.contains(id) {
          continue
        }
        match (obj.get("x"), obj.get("y")) {
          (Some(Number(x, ..)), Some(Number(y, ..))) if x.is_finite() &&
            y.is_finite() => pins[id] = { x, y, }
          _ =>
            return Err(
              "pinned_nodes requires a string id and finite numeric x and y",
            )
        }
      }
    _ => return Err("pinned_nodes must be an array")
  }
  Ok(pins)
}
