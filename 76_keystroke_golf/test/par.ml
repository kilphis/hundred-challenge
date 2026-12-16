open Golf_core
let () =
  let d = Lazy.force Dictionary.default in
  List.iter (fun (t : Targets.t) ->
    let t0 = Sys.time () in
    let r = Solver.solve d t.text in
    let dt = Sys.time () -. t0 in
    match r with
    | None -> Printf.printf "%-14s %-44s  見つからず (%.2fs)\n%!" t.title t.text dt
    | Some keys ->
      Printf.printf "%-14s %-44s  par=%d (%.2fs)  %s\n%!" t.title t.text (List.length keys) dt
        (String.concat " " (List.map Engine.key_label keys))) Targets.all
