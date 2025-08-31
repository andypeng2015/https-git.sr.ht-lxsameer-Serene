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
const ArrayList = std.ArrayList;
const compiler = @import("compiler.zig");
const Compiler = compiler.Compiler;

pub const String = struct {
    data: []const u8,
    len: usize,

    pub fn make(c: *Compiler, data: []const u8) !*String {
        const string = (try c.allocator.create(String)).ptr;
        string.* = String{
            .data = try c.allocator.dupe(u8, data),
            .len = std.mem.len(data),
        };
        return string;
    }

    // ASCII only
    pub fn split(self: *String, c: *Compiler, delim: []const u8) !*ArrayList(*String) {
        const result = ArrayList(*String).init(c.allocator);
        const iter = std.mem.splitSequence(u8, self.*.data, delim);
        while (iter.next()) |val| {
            try result.appendSlice(val);
        }
        return result;
    }

    pub fn splitIter(self: *String, delim: []const u8) !*std.mem.SplitIterator(u8, []const u8) {
        return std.mem.splitSequence(u8, self.*.data, delim);
    }

    pub fn eq(self: *String, other: *String) bool {
        return std.mem.eql(self.*.data, other.*.data);
    }
};
