open Alcotest
open TestCore

let () =
  run "lscz tests"
    [
      ("string-case", [ test_case "Lower case" `Quick test_stu ]);
      (* "string-concat", [ test_case "String mashing" `Quick test_str_concat  ]; *)
      (* "list-concat",   [ test_case "List mashing"   `Slow  test_list_concat ]; *)
    ]
