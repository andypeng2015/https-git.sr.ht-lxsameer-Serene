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

#include "serene/rt/context.h"

#include "serene/rt/engine.h"
#include "serene/rt/impl/hashmap.h"
#include "serene/rt/mm/interface.h"
#include "serene/rt/namespaces.h"
#include "serene/rt/strings.h"
#include "serene/utils.h"
#include "string.h"

#if defined(CTX_DEBUG)
#  define CTX_LOG(FMT, ...) DBG("CTX", FMT __VA_OPT__(, ) __VA_ARGS__)
#else
#  define CTX_LOG(FMT, ...)
#endif

srn_context_t *srn_context_make(srn_engine_t *engine) {
  PANIC_IF_NULL(engine);
  srn_block_id_t block_id = srn_mm_allocate_block(engine->mm);
  srn_context_t *ctx =
      srn_mm_allocate_in_block(engine->mm, block_id, srn_context_t);
  PANIC_IF_NULL(ctx);
  ctx->parent   = nullptr;
  ctx->engine   = engine;
  ctx->block_id = block_id;
  return ctx;
}

/* srn_context_t *srn_context_make_subcontext(srn_context_t *parent, */
/*                                            srn_block_id_t block_id) { */
/*   PANIC_IF_NULL(parent); */
/*   srn_context_t *ctx = */
/*       srn_mm_allocate_in_block(parent->engine->mm, block_id, srn_context_t);
 */
/*   PANIC_IF_NULL(ctx); */
/*   ctx->parent   = parent; */
/*   ctx->engine   = parent->engine; */
/*   ctx->block_id = parent->block_id; */

/*   return ctx; */
/* } */

int srn_context_release(srn_context_t *ctx) {
  PANIC_IF_NULL(ctx);
  if (ctx->block_id != SRN_BLOCK_NO_ID) {
    CTX_LOG("Releasing block: %lu", ctx->block_id)
    srn_mm_release_block(ctx->engine->mm, ctx->block_id);
  }
  return 0;
}

void *srn_allocate(const srn_context_t *ctx, size_t size, size_t alignment) {
  PANIC_IF_NULL(ctx);
  return srn_mm_allocate_in_block_aligned(ctx->engine->mm, ctx->block_id, size,
                                          alignment);
}

void srn_release(const srn_context_t *ctx, void *ptr) {
  // No Op.
  // This is just for future proofing
}

srn_error_t *srn_context_register_namespace(srn_context_t *ctx,
                                            srn_namespace_t *ns) {
  PANIC_IF_NULL(ctx);
  PANIC_IF_NULL(ns);

  hmap_t m = ctx->engine->namespaces == nullptr ? hmap_empty(ctx)
                                                : *ctx->engine->namespaces;

  if (ctx->engine->namespaces == nullptr) {
    // It's the first namespace that we need to register. So we have to allocate
    // space for the pointer to each head of the hmap_t that we create. We
    // mutate the same pointer value. So the below allocation is going to be
    // used over and over again.
    ctx->engine->namespaces = srn_mm_immortal_allocate_aligned(
        ctx->engine->mm, sizeof(uintptr_t), alignof(uintptr_t));
  };

  srn_spinlock_lock(&ctx->engine->ns_lock);
  hmap_key_t k = {.data = (void *)ns->name, .len = srn_string_length(ns->name)};

  m = hmap_insert(ctx, &m, &k, (void *)ns);
  // We are mutating the `ctx->engine->namespaces` in place. But the actual
  // elements of the map are immutable and persistent.
  memcpy(ctx->engine->namespaces, &m, sizeof(hmap_t));

  srn_spinlock_unlock(&ctx->engine->ns_lock);
  return nullptr;
}
