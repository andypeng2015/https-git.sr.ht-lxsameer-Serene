(* exception SyntaxError of string;; *)
open Lscz.Metadata

type syntax =
  | Number of metadata * int
  | Boolean of metadata * bool
  (* | Symbol of string *)
;;

type stream =
  { mutable line : int;
    mutable col : int;
    mutable chr : char list;
    chan : in_channel;
  };;


let make_stream channel =
  { line = 0; col = 0; chr = []; chan = channel };;

let read_char stm =
  match stm.chr with
  | [] ->
     let c = input_char stm.chan in
     if c = '\n'
        then
          let _ = stm.line <- stm.line + 1 and _ = stm.col <- 0 in
          c
     else let _ = stm.col <- stm.col + 1 in c
  | c :: rest ->
     let _ = stm.col <- stm.col + 1 and _ = stm.chr <- rest in c
;;

let unread_char stm c =
  stm.chr <- c :: stm.chr
;;

let is_whitespace c =
  c = ' ' || c = '\t' || c = '\n'
;;


(* let is_terminator c = *)
(*   c = '(' || c = ')' || c = '[' || c= ']' || c = '\'' || c = '"' || c = '#' || c = '`' *)
(* ;; *)

let rec skip_whitespace stm =
  let c = read_char stm in
  if is_whitespace c then
    skip_whitespace stm
  else
    unread_char stm c;
    ()
;;


let is_digit c =
  let code = Char.code c in
  code >= Char.code('0') && code <= Char.code('9')
;;


let rec read_number stm acc =
  let nc = read_char stm in
  if is_digit nc then
    read_number stm (acc ^ (Char.escaped nc))
  else
    let _ = unread_char stm nc in
    Number (at 0l 0l 0l 0l, int_of_string acc)
;;


(* let rec read_symbol stm acc = *)
(*   let c = read_char stm in *)
(*   if (not @@ is_digit c) && (not @@ is_terminator c) && (not @@ is_whitespace c) then *)
(*     read_symbol stm (acc ^ (Char.escaped c)) *)
(*   else acc *)


let read_expr stm =
  skip_whitespace stm;
  let c = read_char stm in
  if is_digit c then
    read_number stm (Char.escaped c)
  else
    if c = 't' then Boolean (at 0l 0l 0l 0l, true) else Boolean (at 0l 0l 0l 0l, false)
;;

let rec repl stm =
  print_string "> ";
  flush stdout;
  let expr = read_expr stm in
  print_string ":: ";
  match expr with
  | Number (_,v) -> print_int v;
  | Boolean (_,b) -> print_string @@ if b then "true" else "false";
  print_newline ();
  repl stm;;

let () =
  let stm = make_stream stdin in
  repl stm;;
