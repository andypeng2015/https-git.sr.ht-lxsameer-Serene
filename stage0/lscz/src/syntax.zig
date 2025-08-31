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
const Compiler = compiler.Compiler;

pub const Location = struct {
    line: u32,
    col: u32,
    buf: *u8, // Pointer to the beginning of the source buffer
};
pub const SyntaxType = enum {
    Atom,
    String,
    Number,
    List,
    Seq,
    Quote,
    QuasiQuote,
};

pub const Keyword = struct {
    name: []const u8,
    ns: []const u8,
};

pub const SyntaxData = union(SyntaxType) {
    atom: *Atom,
    keyword: *Keyword,
    number: f64,
    string: []const u8,
    list: std.ArrayList(*Syntax),
    seq: std.ArrayList(*Syntax),
    quote: *Syntax,
    quasi_quote: *Syntax,

    pub fn initAtom(c: *Compiler, name: []const u8) !*SyntaxData {
        const n = try c.allocator.create(SyntaxData);
        n.* = SyntaxData{ .atom = try c.allocator.dupe(u8, name) };
        return n;
    }

    pub fn initNumber(c: *Compiler, val: f64) !*SyntaxData {
        const n = try c.allocator.create(SyntaxData);
        n.* = SyntaxData{ .number = val };
        return n;
    }

    pub fn initString(c: *Compiler, s: []const u8) !*SyntaxData {
        const n = try c.allocator.create(SyntaxData);
        n.* = SyntaxData{ .string = try c.allocator.dupe(u8, s) };
        return n;
    }

    pub fn initList(c: *Compiler) !*SyntaxData {
        const n = try c.allocator.create(SyntaxData);
        n.* = SyntaxData{ .list = std.ArrayList(*SyntaxData).init(.callocator) };
        return n;
    }

    pub fn initSeq(c: *Compiler) !*SyntaxData {
        const n = try c.allocator.create(SyntaxData);
        n.* = SyntaxData{ .seq = std.ArrayList(*SyntaxData).init(.callocator) };
        return n;
    }

    pub fn initQuote(c: *Compiler, val: *Syntax) !*SyntaxData {
        const n = try c.allocator.create(SyntaxData);
        n.* = SyntaxData{ .quote = val };
        return n;
    }

    pub fn initQuasiQuote(c: *Compiler, val: *Syntax) !*SyntaxData {
        const n = try c.allocator.create(SyntaxData);
        n.* = SyntaxData{ .quasi_quote = val };
        return n;
    }
};

pub const Syntax = struct {
    data: *SyntaxData,
    location: *Location,

    pub fn init(c: *Compiler, data: *SyntaxData, at: *Location) !*Syntax {
        const s = try c.allocator.create(Syntax);
        s.* = Syntax{ .data = data, .location = at };
    }
};
