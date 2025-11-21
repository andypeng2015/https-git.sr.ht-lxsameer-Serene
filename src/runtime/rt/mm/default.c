/* -*- C -*-
 * Serene programming language
 * Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>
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

#include <stdlib.h>

#include "serene/rt/mm/interface.h"
#include "serene/utils.h"

#include <assert.h>
#include <inttypes.h>
#include <string.h>

#if defined(_WIN32)
#  include <windows.h>
#elif defined(__unix__) || defined(__APPLE__)
#  include <unistd.h>
#elif defined(__wasm__)
#  define WASM_PAGE_SIZE 65536U
#endif

size_t srn_get_os_page_size(void) {
#if defined(_WIN32)
  SYSTEM_INFO si;
  GetSystemInfo(&si);
  return (size_t)si.dwPageSize;
#elif defined(__unix__) || defined(__APPLE__)
  long sz = sysconf(_SC_PAGESIZE);
  return (sz > 0) ? (size_t)sz : FALLBACK_PAGE_SIZE;
#elif defined(__wasm__)
  return WASM_PAGE_SIZE;
#else
  return FALLBACK_PAGE_SIZE;
#endif
}

// -----------------------------------------------------------------------------
// Helper functions
// -----------------------------------------------------------------------------
static inline bool is_block_id_free(const srn_mm_t *mm, uint16_t bit) {
  PANIC_IF(bit >= 256, "Bit position is out of block_bitmap boundaries.");

  // divide by 64, which 64-bit word
  uint64_t index = bit >> 6U;
  // remainder, which bit in that word
  unsigned offset = bit & 63U;

  return ((mm->block_bitmap[index] >> offset) & 1ULL) == 0;
}

static inline void allocated_block_id(srn_mm_t *mm, uint16_t bit) {
  PANIC_IF(bit >= 256, "Bit position is out of block_bitmap boundaries.");

  // divide by 64, which 64-bit word
  uint64_t index = bit >> 6U;
  // remainder, which bit in that word
  unsigned offset = bit & 63U;

  mm->block_bitmap[index] |= (1ULL << offset);
}
static inline int find_a_free_block_id(const srn_mm_t *mm) {
#if defined(__GNUC__) || defined(__clang__)
  for (int i = 0; i < 4; i++) {
    uint64_t word = mm->block_bitmap[i];

    if (~word) {
      // invert, then find first 1 bit
      int bit = __builtin_ctzll(~word);
      return (i * 64) + bit;
    }
  }
  return -1;
#else
  // Fallback
  for (int i = 0; i < 4; i++) {
    uint64_t word = mm->block_bitmap[i];
    if (word != ~0ULL) {
      uint64_t mask = ~word;
      int bit       = 0;
      while ((mask & 1ULL) == 0) {
        mask >>= 1;
        bit++;
      }
      return (i * 64) + bit;
    }
  }
  return -1;
#endif
}

// An abstraction over ID->Block operation
static inline srn_block_t *get_block(const srn_mm_t *mm,
                                     srn_block_id_t block_id) {
  if (block_id < mm->block_count) {
    return mm->blocks[block_id];
  }
  return nullptr;
}

// Just a proxy functions to the standard stdlib malloc/free
// later on if we decided to use mimalloc or something or even
// our own malloc, we can plug them in like this
static void *stdlib_allocator(size_t size) { return malloc(size); }
static void stdlib_releaser(void *ptr) { free(ptr); }

static srn_memory_provider_t stdlib_provider = {
    .allocate = &stdlib_allocator,
    .release  = &stdlib_releaser,
};

static inline size_t closest_multiple(size_t x, size_t m) {
  size_t half = m / 2;
  return (x + half) / m * m;
}

// Return the size of the payload section of the block
static inline size_t block_capacity(const srn_block_t *block) {
  return block->size - offsetof(srn_block_t, base);
}

// Return the size of remaining free space in the `block`
static inline size_t block_remaining(const srn_block_t *block) {

  return block_capacity(block) - block->offset;
}

static inline void init_block(srn_mm_t *mm, srn_block_t *block) {
  PANIC_IF_NULL(mm);
  block->next = nullptr;
  // This is the current head
  block->current_head = nullptr;
  block->size         = mm->block_size;
  block->offset       = 0;
}

// Allocate a block worth of memory using the memory provider. This is an
// internal function and it will NOT allocate block_id nor track the block
// via the memory manager by default.
static inline void *alloc_block_internal(srn_mm_t *mm) {
  PANIC_IF_NULL(mm);
  srn_block_t *block = (srn_block_t *)mm->provider->allocate(mm->block_size);
  PANIC_IF_NULL(block);
  init_block(mm, block);
  return block;
}

// This is the main allocation logic that allocates the space in the given
// block. Other public functions have to use this fuction to operate.
static inline void *alloc_in_block(srn_mm_t *mm, srn_block_t *block,
                                   size_t size, size_t alignment) {
  // Looking for a possible head
  srn_block_t *target_block = block->current_head;

  if (target_block == nullptr) {
    // This block is already the head
    target_block = block;
  }

  size_t base_off    = target_block->offset;
  size_t aligned_off = (base_off + (alignment - 1)) & ~(alignment - 1);

  if (alignment + size > block_capacity(target_block)) {
    TODO("We need to allocate a larger block");
  }

  // TODO(lxsameer): We end up wasting space here. because we always allocate
  // memory in starting from the head. Everytime we can't find space in a block
  // we allocate a new one in the chain and never look back. We might want to
  // walk the list to find space in any intermediate block before allocating a
  // new one.
  if (aligned_off + size > block_remaining(target_block)) {
    // We need to create a new head for this block list

    // Lock the root block. to avoid a lock race.
    // We're not locking any intermediate block because we MUST never
    // let user have access to the intermediate blocks. All the block
    // operations should go through the root node. In context of memory manager,
    // root block is the one that gets the block id.
    srn_spinlock_lock(&block->lock);

    srn_block_t *b = alloc_block_internal(mm);
    init_block(mm, b);
    b->current_head            = nullptr;
    target_block->current_head = b;

    // Walk the list and accommodate b into the list
    srn_block_t *tmp_block = block;
    while (tmp_block->next != nullptr) {
      tmp_block               = tmp_block->next;
      tmp_block->current_head = b;
    }

    tmp_block->next = b;
  }

  void *ptr            = target_block->base + aligned_off;
  target_block->offset = aligned_off + size;
  srn_spinlock_unlock(&block->lock);
  return ptr;
}

// -----------------------------------------------------------------------------
// Public API
// -----------------------------------------------------------------------------
size_t srn_get_block_size(void) {
  const size_t ps = srn_get_os_page_size();
  return closest_multiple(DESIRED_BLOCK_SIZE, ps);
}

srn_mm_t *srn_init_memory_manager() {
  srn_mm_t *mm = malloc(sizeof(srn_mm_t));
  PANIC_IF_NULL(mm);

  mm->provider = &stdlib_provider;
  memset(mm->block_bitmap, 0, sizeof(mm->block_bitmap));

  mm->block_count = 0;
  mm->block_size  = srn_get_block_size();
  PANIC_IF(mm->block_size <= sizeof(srn_block_t),
           "Wrong block size. Modify DESIRED_BLOCK_SIZE to a larger number");

  srn_spinlock_init(&mm->lock);
#if SERENE_DEBUG
  mm->stats.allocated_pages      = 0;
  mm->stats.total_allocations    = 0;
  mm->stats.total_os_allocations = 0;
  mm->stats.total_blocks         = 0;
#endif
  return mm;
}

void srn_shutdown_memory_manager(srn_mm_t *mm) {
  PANIC_IF_NULL(mm);
  assert(mm->provider != nullptr);

  for (size_t i = 0; i < mm->block_count; i++) {
    mm->provider->release(mm->blocks[i]);
  }
  mm->provider->release(mm);
}

void *srn_allocate_in_block_aligned(srn_mm_t *mm, srn_block_id_t block_id,
                                    size_t size, size_t alignment) {
  srn_block_t *block = get_block(mm, block_id);
  PANIC_IF_NULL(block);

  return alloc_in_block(mm, block, size, alignment);
}

void srn_unlock_memory_manager(srn_mm_t *mm) { srn_spinlock_unlock(&mm->lock); }

void srn_lock_memory_manager(srn_mm_t *mm) { srn_spinlock_lock(&mm->lock); }

srn_block_id_t srn_allocate_block(srn_mm_t *mm) {
  PANIC_IF(mm->block_count >= MAX_NUMBER_OF_BLOCKS - 1, "Out of memory");

  srn_lock_memory_manager(mm);
  srn_block_t *block = alloc_block_internal(mm);
  int index          = find_a_free_block_id(mm);
  PANIC_IF(index == -1, "Couldn't allocate a block id. This is a bug!");

  init_block(mm, block);
  mm->block_count++;
  PANIC_IF(!is_block_id_free(mm, (uint16_t)index),
           "Miscalculated the block id. It is not free. This is a bug!");
  allocated_block_id(mm, (uint16_t)index);
  mm->blocks[(srn_block_id_t)index] = block;

  srn_unlock_memory_manager(mm);

#if SERENE_DEBUG
  mm->stats.total_blocks++;
  mm->stats.total_os_allocations++;
#endif
  return (srn_block_id_t)index;
}

#if SERENE_DEBUG
void srn_mm_print_block_summary(srn_mm_t *mm, srn_block_id_t id) {
  srn_block_t *block = get_block(mm, id);
  PANIC_IF_NULL(block);

  printf("Block: %zu@%lx" PRIXPTR "\n", id, (uintptr_t)block);
  printf("======================================================\n");
  printf("Next:\t");
  if (block->next == nullptr) {
    printf("X\n");
  } else {
    printf("%lx" PRIXPTR "\n", (uintptr_t)block->next);
  }
  printf("Current_Head:\t");
  if (block->current_head == nullptr) {
    printf("X\n");
  } else {
    printf("%lx" PRIXPTR "\n", (uintptr_t)block->current_head);
  }
}

void srn_mm_print_blocks_summary(srn_mm_t *mm) {
  for (size_t d = 0; d <= mm->block_count; d++) {
    srn_mm_print_block_summary(mm, d);
  }
}
#endif
