// Serene programming language
// Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>
//
// This program is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// This program is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with this program.  If not, see <https://www.gnu.org/licenses/>.

const std = @import("std");
const compiler = @import("compiler.zig");
const str = @import("syntax/string.zig");
const err = @import("errors.zig");
const Error = err.Error;

const Compiler = compiler.Compiler;

pub const Atom = struct {
    name: str.String,
    ns: ?str.String,

    pub fn make(c: *Compiler, val: str.String) (Error || std.mem.Allocator.Error)!*Atom {
        const a = (try c.allocator.make(Atom)).ptr;
        const parts = str.Split(val, "/");

        switch (parts.len) {
            2 => {
                a.name = parts[1];
                a.ns = parts[0];
            },
            1 => {
                a.name = parts[0];
                a.ns = null;
            },
            else => return Error.InvalidAtom,
        }
    }
};
