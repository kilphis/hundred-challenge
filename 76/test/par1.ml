open Golf_core
let () =
  let d = Lazy.force Dictionary.default in
  let target = Sys.argv.(1) in
  let ms = int_of_string Sys.argv.(2) in
  let t0 = Sys.time () in
  (match Solver.solve ~max_states:ms d target with
   | None -> Printf.printf "見つからず"
   | Some keys -> Printf.printf "par=%d  %s" (List.length keys) (String.concat " " (List.map Engine.key_label keys)));
  Printf.printf "  (%.2fs)\n" (Sys.time () -. t0)
