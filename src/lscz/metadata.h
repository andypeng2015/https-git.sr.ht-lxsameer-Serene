/* -*- C++ -*-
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

#include <string>

namespace serene {

/// It represents a location in the input string to the parser via `line`,
struct Location {
  // A pointer to the first byte of the buffer that is owned by the source
  // manager
  const unsigned char *buff = nullptr;

  unsigned short int line = 0;
  unsigned short int col  = 0;
  size_t len              = 0;

  bool knownLocation = true;

  std::string toString() const;

  Location() = default;
  explicit Location(const unsigned char *buff, unsigned short int line,
                    unsigned short int col, size_t len,
                    bool knownLocation = true)
      : buff(buff), line(line), col(col), len(len),
        knownLocation(knownLocation) {};

  Location(Location &loc)  = default;
  Location(Location &&loc) = default;

  /// Returns an unknown location for the given \p ns.
  static Location UnknownLocation() {
    return Location(nullptr, 0, 0, 0, false);
  }

  ~Location() = default;
};

void incLocation(Location &, const char *);
void decLocation(Location &, const char *);

class Metadata {
  Location loc;
};

} // namespace serene
