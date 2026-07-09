# Serene programming language
# Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

# Helpers for the USDT (SDT) tracepoints defined through serene/rt/trace.h. perf
# keys a uprobe to a file's build-id, and a recompile changes the build-id, so a
# probe registered against an earlier build points into an image the new process
# never maps. It then never fires and every count reads zero. These scripts keep
# the registered probes matched to the binary that is actually run. Run
# probes-refresh after each recompile.
{ stdenv
, writeScriptBin
, linuxPackages
, binutils
}:
let
  perf = "${linuxPackages.perf}/bin/perf";
  readelf = "${binutils}/bin/readelf";

  # The example the fiber tracepoints are usually exercised against. Every script
  # takes an optional path argument to override it.
  defaultBin = "build/examples/fibers/fiber_example.12_http_server";

  # Remove every registered serene probe and drop perf's cached copy of the
  # binary, so a later re-add cannot resolve against a stale build-id.
  probes-clear = writeScriptBin "probes-clear" ''
    #! ${stdenv.shell}
    set -eu
    BIN="''${1:-${defaultBin}}"

    sudo ${perf} probe -d 'sdt_serene:*' 2>/dev/null || true

    if [ -e "$BIN" ]; then
      sudo ${perf} buildid-cache --purge "$BIN" 2>/dev/null || true
    fi

    echo "probes-clear: removed sdt_serene:* and purged the build-id cache for $BIN"
  '';

  # Register every serene probe found in BIN. A binary with no markers is
  # rejected, since perf would otherwise register nothing and each count would
  # read zero with no error to explain it.
  probes-add = writeScriptBin "probes-add" ''
    #! ${stdenv.shell}
    set -eu
    BIN="''${1:-${defaultBin}}"

    if [ ! -e "$BIN" ]; then
      echo "probes-add: no binary at $BIN" >&2
      exit 1
    fi

    if ! ${readelf} -n "$BIN" | grep -q stapsdt; then
      echo "probes-add: $BIN carries no .note.stapsdt markers, rebuild it first" >&2
      exit 1
    fi

    sudo ${perf} probe -x "$BIN" 'sdt_serene:*'
    echo "probes-add: registered sdt_serene:* from $BIN"
  '';

  # The one to run after a recompile. Clears the old probes and cache, then
  # re-registers against the freshly built binary.
  probes-refresh = writeScriptBin "probes-refresh" ''
    #! ${stdenv.shell}
    set -eu
    BIN="''${1:-${defaultBin}}"

    ${probes-clear}/bin/probes-clear "$BIN"
    ${probes-add}/bin/probes-add "$BIN"
  '';
in
{
  inherit probes-clear probes-add probes-refresh;
}
