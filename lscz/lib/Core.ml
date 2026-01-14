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

type error = Absurd [@@deriving show]

type source_id = int

type location = {
  line : int;
  col : int;
  len : int;
  at : source_id;
}
[@@deriving show]

type metadata = { loc : location } [@@deriving show]

type number_type =
  | I64
  | I32
  | F64
[@@deriving show]

let metadata_at line col len at = { loc = { line; col; len; at } }

(* Technically this is incorrect, but we have to handle the negative case manually *)
type universe_level = int

type serene_type =
  | TU of universe_level
  | TNumber of number_type
[@@deriving show]

type number =
  | I64 of int64
  | I32 of int32
  | F64 of float
[@@deriving show]

type expr =
  | ENumber of metadata * number
  | EType of metadata * serene_type
[@@deriving show]
