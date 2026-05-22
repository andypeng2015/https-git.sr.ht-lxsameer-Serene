/* -*- C -*-
 * Serene programming language
 * Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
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

#include <stdio.h>
#include <stdlib.h>

#include "chaos/reader.h"
#include "serene/rt/context.h"
#include "serene/rt/core.h"
#include "serene/rt/engine.h"
#include "serene/rt/mm/interface.h"
#include "serene/rt/namespaces.h"
#include "serene/rt/print.h"
#include "serene/rt/strings.h"

// Slurp a file into a fresh malloc'd null-terminated buffer.
static char *slurp_file(const char *path, size_t *out_len) {
  FILE *f = fopen(path, "rb");
  if (f == nullptr) {
    (void)fprintf(stderr, "chaos: cannot open '%s'\n", path);
    return nullptr;
  }
  if (fseek(f, 0, SEEK_END) != 0) {
    (void)fclose(f);
    return nullptr;
  }
  long size = ftell(f);
  if (size < 0) {
    (void)fclose(f);
    return nullptr;
  }
  rewind(f);
  char *buf = malloc((size_t)size + 1);
  if (buf == nullptr) {
    (void)fclose(f);
    return nullptr;
  }
  size_t got = fread(buf, 1, (size_t)size, f);
  (void)fclose(f);
  if (got != (size_t)size) {
    free(buf);
    return nullptr;
  }
  buf[size] = '\0';
  *out_len = (size_t)size;
  return buf;
}

int main(int argc, char **argv) {
  if (argc != 2) {
    (void)fprintf(stderr, "usage: %s <file>\n", argc > 0 ? argv[0] : "chaos");
    return 1;
  }

  size_t src_len = 0;
  char *src = slurp_file(argv[1], &src_len);
  if (src == nullptr) {
    return 1;
  }

  srn_mm_t *mm = srn_mm_init();
  srn_engine_t *engine = srn_engine_make(mm);
  srn_context_t *ctx = srn_context_make(engine);

  srn_value_t *ns_name = srn_string_make(ctx, &absurd_metadata, "chaos.user");
  srn_value_t *ns_v = srn_namespace_make(ctx, &absurd_metadata, AS_STRING(ns_name));
  srn_namespace_t *ns = AS_NS(ns_v);
  (void)srn_context_register_namespace(ctx, ns);

  chaos_reader_t r;
  chaos_reader_init(&r, ctx, ns, /*buffer_id=*/0, src, src_len);

  int exit_code = 0;
  for (;;) {
    srn_value_t *v = chaos_read(&r);
    if (v == nullptr) {
      if (r.status == CHAOS_READ_EOF) {
        break;
      }
      (void)fprintf(stderr, "chaos: %s:%u:%u: %s\n", argv[1], (unsigned)r.error_line,
                    (unsigned)r.error_col, r.error_msg != nullptr ? r.error_msg : "read error");
      exit_code = 1;
      break;
    }
    srn_value_println(stdout, ctx, v);
  }

  (void)srn_context_release(ctx);
  srn_engine_shutdown(engine);
  srn_mm_shutdown(mm);
  free(src);
  return exit_code;
}
