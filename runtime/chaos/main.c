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

#include "chaos/reader.h"
#include "serene/rt/context.h"
#include "serene/rt/core.h"
#include "serene/rt/engine.h"
#include "serene/rt/mm/interface.h"
#include "serene/rt/namespaces.h"
#include "serene/rt/print.h"
#include "serene/rt/src_manager.h"
#include "serene/rt/strings.h"

#define DRIVER_NS_NAME "serene.user"

int main(int argc, char **argv) {
  if (argc != 2) {
    (void)fprintf(stderr, "usage: %s <file>\n", argc > 0 ? argv[0] : "chaos");
    return 1;
  }

  srn_mm_t *mm = srn_mm_init();
  srn_engine_t *engine = srn_engine_make(mm);
  srn_context_t *ctx = srn_context_make(engine);

  // Register a namespace for the driver. Until the ns -> path mapping
  // is wired through the source manager, chaos_read needs the buffer
  // to be loaded externally, which we do right after.
  srn_value_t *name_val = srn_string_make(ctx, nullptr, DRIVER_NS_NAME);
  srn_value_t *ns_val = srn_namespace_make(ctx, nullptr, name_val->as.string);
  srn_namespace_t *ns = ns_val->as.ns;
  (void)srn_context_register_namespace(ctx, ns);

  srn_src_buffer_t *buf = srn_src_load_file(&engine->src_mgr, ns, argv[1]);
  if (buf == nullptr) {
    (void)fprintf(stderr, "chaos: cannot load '%s'\n", argv[1]);
    (void)srn_context_release(ctx);
    srn_engine_shutdown(engine);
    srn_mm_shutdown(mm);
    return 1;
  }

  chaos_read_result_t *r = chaos_read(ctx, DRIVER_NS_NAME);
  int exit_code = 0;
  if (r->status == CHAOS_READ_OK) {
    for (size_t i = 0; i < r->count; i++) {
      srn_syntax_println(stdout, ctx, r->nodes[i]);
    }
  } else {
    (void)fprintf(stderr, "chaos: %s:%u:%u: %s\n", argv[1], (unsigned)r->error_line,
                  (unsigned)r->error_col, r->error_msg != nullptr ? r->error_msg : "read error");
    exit_code = 1;
  }

  (void)srn_context_release(ctx);
  srn_engine_shutdown(engine);
  srn_mm_shutdown(mm);
  return exit_code;
}
