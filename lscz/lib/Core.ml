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

module type Monad = sig
  type 'a t

  val return : 'a -> 'a t
  val ( >>= ) : 'a t -> ('a -> 'b t) -> 'b t
  val ( >> ) : 'a t -> 'b t -> 'b t
end

type error = Absurd [@@deriving show]
type source_id = int
type location = { line : int; col : int; len : int; at : source_id }
type metadata = { loc : location }
type 'a resultT = OK of 'a | Err of metadata * error [@@deriving show]

let ok a = Ok a
let failure m e = Err (m, e)

module Result : Monad with type 'a t = 'a resultT = struct
  type 'a t = 'a resultT

  let return a = OK a

  let ( >>= ) m f =
    match m with
    | OK x -> f x
    | Err (md, e) -> Err (md, e)

  let ( >> ) a b =
    match a with
    | OK _ -> b
    | Err (md, e) -> Err (md, e)
end
