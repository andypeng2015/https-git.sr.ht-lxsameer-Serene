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
const ArenaAllocator = std.heap.ArenaAllocator;

const LogLevel = enum {
    TRACE,
    DEBUG,
    INFO,
    WARN,
    ERROR,
};

pub const CompilerConfig = struct {
    //log_level: LogLevel,
    load_paths: ArrayList([]const u8),
};

const SourceManager = struct {
    sources: std.AutoHashMap([]u8, []u8),
};

pub const Compiler = struct {
    source_manager: *SourceManager,
    general_counter: std.atomic.Value(i32),
    allocator: std.mem.Allocator,
    config: CompilerConfig,
};

pub fn init(root_allocator: std.mem.Allocator, config: *CompilerConfig) !*Compiler {
    var compiler: *Compiler = try root_allocator.create(Compiler);
    compiler.allocator = root_allocator;
    compiler.config = config.*;

    const src_manager: *SourceManager = try root_allocator.create(SourceManager);
    src_manager.sources = std.AutoHashMap([]u8, []u8).init(root_allocator);

    compiler.source_manager = src_manager;
    compiler.general_counter = std.atomic.Value(i32).init(0);

    return compiler;
}
