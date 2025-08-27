/*
 * Serene programming language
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
 */
#pragma once

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct Arena Arena;

typedef struct HamtObject {
  // The actual data of the node, on Leaf nodes it will
  // be the value, on the vertecies it will be prefix,
  // and basically it will be context dependant
  unsigned char *data;

  // Size of the data stored in this object. Basically the size
  // of data's type;
  ptrdiff_t len;

  // Optional tag for the user of this hashmap, it can be the syntax
  // type or what ever based on the need. it can be a pointer, or
  // a flag storage.
  uintptr_t tag;
} HamtObject;

typedef struct HamtNode {
  struct HamtNode *children[4]; // our fan out is 4
  HamtObject key;
  HamtObject Value;
} HamtNode;

typedef struct HamtMap {
  Arena *storage;
  HamtNode **root;
} HamtMap;

typedef HamtObject *(*HamtUpdateFn)(const HamtObject *old_v, int possible_error);

/* HamtObject *hamt_lookup(HamtMap **map, HamtObject *k); */
/* int hamt_insert(HamtMap **map, HamtObject *k, HamtObject *v); */
/* int hamt_update(HamtMap **map, HamtObject *k, HamtUpdateFn); */
