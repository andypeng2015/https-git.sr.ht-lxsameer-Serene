open Alcotest

let string_eq a b = (check string) "Same string" a b
let test_stu () = string_eq "hell" "hello"
