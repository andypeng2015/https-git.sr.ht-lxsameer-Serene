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

open Metadata
open Base

type 'a resultT = OK of 'a | Err of metadata * error
[@@deriving show]
;;

let ok a = Ok a
;;

let failure m e = Err (m, e)
;;

module Result : Base.Monad with type 'a t = 'a resultT = struct
  type 'a t = 'a resultT

  let return a = Ok a
  let (>>=) m f =
    match m with
    | Ok x -> Ok (f x)
    | Err (x,y) -> Err (x,y)

  let (>>) a b = a >>= fun _ -> b
end;;
