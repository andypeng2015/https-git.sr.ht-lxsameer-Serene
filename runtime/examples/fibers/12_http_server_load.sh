#!/usr/bin/env bash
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

# Load test companion for the 12_http_server example. Start the server first,
# then run this script. It fires N concurrent requests and tallies the HTTP
# status codes, a healthy run reports every request as 200.
#
# Usage:
#   ./12_http_server_load.sh [count] [url]
#
# Defaults are 100 connections against http://127.0.0.1:8080/. Each worker
# fiber sleeps a random 1 to 5 seconds before replying, so a concurrent batch
# finishes in about 5 seconds. A total near count * seconds means the server
# serialized the requests instead of interleaving them.

set -euo pipefail

count="${1:-100}"
url="${2:-http://127.0.0.1:8080/}"

echo "firing $count concurrent requests at $url"

start=$SECONDS
for ((i = 1; i <= count; i++)); do
  curl -s -o /dev/null --max-time 30 -w "%{http_code}\n" "$url" &
done | sort | uniq -c
echo "took $((SECONDS - start))s for $count requests"
