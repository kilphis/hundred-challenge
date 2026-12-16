open Golf_core
let () =
  let d = Lazy.force Dictionary.default in
  List.iter (fun (s : Snippet.t) ->
    Printf.printf "%s\t%s\t%s\t%d\n" (Snippet.trigger_text s) (String.escaped s.raw.replacement) s.raw.options s.raw.priority) d.all
