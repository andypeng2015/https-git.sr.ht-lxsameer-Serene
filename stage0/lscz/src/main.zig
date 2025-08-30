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
const linenoise = @import("linenoize").Linenoise;
const compiler = @import("compiler.zig");

const log = std.log.scoped(.main);

pub fn repl(_: [][:0]u8) !void {
    var buf: [std.fs.max_path_bytes]u8 = undefined;
    const path: []const u8 = try std.process.getCwd(&buf);

    var root_arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer root_arena.deinit();
    const root_allocator = root_arena.allocator();

    const config: *compiler.CompilerConfig = try root_allocator.create(compiler.CompilerConfig);
    config.load_paths = std.ArrayList([]const u8).init(root_allocator);
    try config.load_paths.append(path);

    const c = try compiler.init(root_allocator, config);
    var ln = linenoise.init(c.allocator);

    defer ln.deinit();

    defer ln.history.save(".lscz_history") catch log.err("Failed to save history", .{});

    while (try ln.linenoise("λ> ")) |input| {
        defer root_allocator.free(input);
        std.debug.print("input: {s}\n", .{input});
        try ln.history.add(input);
    }
}

pub fn build(_: [][:0]u8) !void {
    log.err("Not implemented yet\n", .{});
}

pub fn usage() !void {
    std.debug.print("lscz COMMAND ...\n", .{});
    std.debug.print(
        \\   repl            - Run a Repl
        \\   build NAMESPACE - Build the given namespace
    , .{});
}

pub fn main() !void {
    const gpa = std.heap.page_allocator;
    var args = try std.process.argsAlloc(gpa);
    defer std.process.argsFree(gpa, args);

    if (args.len < 2) {
        return usage();
    }

    const subcmd = args[1];

    if (std.mem.eql(u8, subcmd, "repl")) {
        try repl(args[2..]);
    } else if (std.mem.eql(u8, subcmd, "build")) {
        try build(args[2..]);
    } else {
        std.debug.print("Unknown subcommand: {s}\n\n", .{subcmd});
        return usage();
    }
}
