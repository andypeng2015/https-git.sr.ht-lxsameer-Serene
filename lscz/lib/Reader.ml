(* Serene programming language
 * Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 *)

open Core

type syntax =
  | Number of metadata * int
  | Symbol of metadata * string
[@@deriving show]

type state = {
  line : int;
  col : int;
  cache : char list;
  chan : in_channel;
  src : source_id;
}
[@@deriving show]

let make_state src channel = { line = 0; col = 0; cache = []; chan = channel; src }

let get_loc s = (s.line, s.col, s.src)

let metadata_from_loc loc len =
  let line, col, src = loc in
  metadata_at line col len src

let is_eol = function
  | '\n'
  | '\r' ->
    true
  | _ -> false

let is_whitespace c = c = ' ' || c = '\t' || c = '\n'

let is_terminator c = c = '(' || c = ')' || c = '[' || c = ']' || c = '\'' || c = '"' || c = '#' || c = '`'

let is_digit c =
  let code = Char.code c in
  code >= Char.code '0' && code <= Char.code '9'

let advance s c = if is_eol c then { s with line = s.line + 1; col = 0 } else { s with col = s.col + 1 }

let read_char s =
  match s.cache with
  | [] ->
    let c = input_char s.chan in
    (c, advance s c)
  | c :: rest ->
    (* This is a bit awkward to assume that `advance` won't touch the `cache` but it's good enough for it's purpose *)
    let s' = advance s c in
    (c, { s' with cache = rest })

let peek s =
  match s.cache with
  | [] ->
    let c = input_char s.chan in
    (c, { s with cache = c :: [] })
  | c :: rest -> (c, { s with cache = rest })

let rec skip_whitespace s =
  let c, s' = peek s in
  if is_whitespace c then
    skip_whitespace s'
  else
    read_char s'

let read_number s =
  let loc = get_loc s in
  let rec read s acc =
    let nc, s' = peek s in

    if is_digit nc then
      read s' (acc ^ Char.escaped nc)
    else
      Number (metadata_from_loc loc (String.length acc), int_of_string acc)
  in
  read s ""

(* let rec read_symbol stm acc = *)
(*   let c = read_char stm in *)
(*   if (not @@ is_digit c) && (not @@ is_terminator c) && (not @@ is_whitespace c) then *)
(*     read_symbol stm (acc ^ (Char.escaped c)) *)
(*   else acc *)

(* let read_expr stm = *)
(*   skip_whitespace stm; *)
(*   let c = read_char stm in *)
(*   if is_digit c then *)
(*     read_number stm (Char.escaped c) *)
(*   else if c = 't' then *)
(*     Boolean (at 0l 0l 0l 0l, true) *)
(*   else *)
(*     Boolean (at 0l 0l 0l 0l, false) *)

(* let rec repl stm = *)
(*   print_string "> "; *)
(*   flush stdout; *)
(*   let expr = read_expr stm in *)
(*   print_string ":: "; *)
(*   match expr with *)
(*   | Number (_, v) -> print_int v *)
(*   | Boolean (_, b) -> *)
(*     print_string *)
(*     @@ *)
(*     if b then *)
(*       "true" *)
(*     else *)
(*       "false"; *)
(*     print_newline (); *)
(*     repl stm *)

(* let () = *)
(*   let stm = make_stream stdin in *)
(*   repl stm *)
