/*
 * Usage:
 *   1. Define your node type with a 'next' pointer field
 *   2. Use DECLARE_LOCKFREE_QUEUE to create queue type and functions
 *   3. Initialize with queue_init(), use with queue_push/queue_pop
 *
 * Example:
 *   typedef struct my_node {
 *       int data;
 *       struct my_node* next;
 *   } my_node_t;
 *
 *   DECLARE_LOCKFREE_QUEUE(my_queue, my_node_t)
 *
 *   my_queue_t queue;
 *   my_queue_init(&queue);
 *   my_queue_push(&queue, node);
 *   my_node_t* node = my_queue_pop(&queue);
 */

#ifndef SRN_QUEUE_H
#define SRN_QUEUE_H

#include <stdatomic.h>
#include <stdbool.h>
#include <stddef.h>

/*
 * Generic Lock-Free Queue Declaration Macro
 *
 * This macro generates a complete lock-free queue implementation for any node type.
 * The node type must have a 'next' pointer field.
 *
 * Parameters:
 *   queue_name - Name prefix for the queue type and functions
 *   node_type  - Type of nodes stored in the queue (must have 'next' field)
 *
 * Generated types:
 *   {queue_name}_t - The queue structure type
 *
 * Generated functions:
 *   {queue_name}_init(queue*)     - Initialize empty queue
 *   {queue_name}_destroy(queue*)  - Destroy queue (GC-compatible)
 *   {queue_name}_push(queue*, node*) - Add node to tail (lock-free)
 *   {queue_name}_pop(queue*)      - Remove node from head (lock-free)
 *   {queue_name}_count(queue*)    - Get approximate node count
 *   {queue_name}_empty(queue*)    - Check if queue appears empty
 */
#define DECLARE_LOCKFREE_QUEUE(queue_name, node_type)                                              \
                                                                                                   \
  /* Queue structure for queue_name */                                                             \
  typedef struct {                                                                                 \
    atomic_uintptr_t head; /* Atomic pointer to head node (as uintptr_t) */                        \
    atomic_uintptr_t tail; /* Atomic pointer to tail node (as uintptr_t) */                        \
    atomic_size_t count;   /* Approximate count of nodes */                                        \
  } queue_name##_t;                                                                                \
                                                                                                   \
  /* Initialize the lock-free queue */                                                             \
  static inline int queue_name##_init(queue_name##_t *queue) {                                     \
    atomic_store(&queue->head, (uintptr_t)NULL);                                                   \
    atomic_store(&queue->tail, (uintptr_t)NULL);                                                   \
    atomic_store(&queue->count, 0);                                                                \
    return 0; /* Always succeeds (no resources to allocate) */                                     \
  }                                                                                                \
                                                                                                   \
  /* Destroy the lock-free queue (GC-compatible) */                                                \
  static inline void queue_name##_destroy(queue_name##_t *queue) {                                 \
    /* With Boehm GC, we don't need to manually free nodes */                                      \
    /* The GC will collect them automatically when no longer referenced */                         \
    atomic_store(&queue->head, (uintptr_t)NULL);                                                   \
    atomic_store(&queue->tail, (uintptr_t)NULL);                                                   \
    atomic_store(&queue->count, 0);                                                                \
  }                                                                                                \
                                                                                                   \
  /* Lock-free push operation using Michael & Scott algorithm */                                   \
  static inline void queue_name##_push(queue_name##_t *queue, node_type *entry) {                  \
    entry->next = NULL;                                                                            \
                                                                                                   \
    while (true) {                                                                                 \
      node_type *last = (node_type *)atomic_load(&queue->tail);                                    \
                                                                                                   \
      if (last == NULL) {                                                                          \
        /* Empty queue case - try to set both head and tail */                                     \
        if (atomic_compare_exchange_weak(&queue->head, &(uintptr_t){(uintptr_t)NULL},              \
                                         (uintptr_t)entry)) {                                      \
          atomic_store(&queue->tail, (uintptr_t)entry);                                            \
          atomic_fetch_add(&queue->count, 1);                                                      \
          return;                                                                                  \
        }                                                                                          \
      } else {                                                                                     \
        /* Try to link entry at the end of the list */                                             \
        node_type *next = last->next;                                                              \
        if (next == NULL) {                                                                        \
          /* last->next is NULL, try to link entry here */                                         \
          if (atomic_compare_exchange_weak((atomic_uintptr_t *)&last->next,                        \
                                           &(uintptr_t){(uintptr_t)NULL}, (uintptr_t)entry)) {     \
            /* Successfully linked, now try to swing tail to entry */                              \
            atomic_compare_exchange_weak(&queue->tail, &(uintptr_t){(uintptr_t)last},              \
                                         (uintptr_t)entry);                                        \
            atomic_fetch_add(&queue->count, 1);                                                    \
            return;                                                                                \
          }                                                                                        \
        } else {                                                                                   \
          /* Help advance tail if it's lagging behind */                                           \
          atomic_compare_exchange_weak(&queue->tail, &(uintptr_t){(uintptr_t)last},                \
                                       (uintptr_t)next);                                           \
        }                                                                                          \
      }                                                                                            \
      /* Retry the entire operation */                                                             \
    }                                                                                              \
  }                                                                                                \
                                                                                                   \
  /* Lock-free pop operation */                                                                    \
  static inline node_type *queue_name##_pop(queue_name##_t *queue) {                               \
    while (true) {                                                                                 \
      node_type *head = (node_type *)atomic_load(&queue->head);                                    \
      node_type *tail = (node_type *)atomic_load(&queue->tail);                                    \
                                                                                                   \
      if (head == NULL) {                                                                          \
        return NULL; /* Empty queue */                                                             \
      }                                                                                            \
                                                                                                   \
      node_type *next = head->next;                                                                \
                                                                                                   \
      /* Check if head is still consistent */                                                      \
      if (head != (node_type *)atomic_load(&queue->head)) {                                        \
        continue; /* Head changed during read, retry */                                            \
      }                                                                                            \
                                                                                                   \
      if (head == tail) {                                                                          \
        if (next == NULL) {                                                                        \
          return NULL; /* Queue is empty */                                                        \
        }                                                                                          \
        /* Help advance tail pointer */                                                            \
        atomic_compare_exchange_weak(&queue->tail, &(uintptr_t){(uintptr_t)tail},                  \
                                     (uintptr_t)next);                                             \
      } else {                                                                                     \
        /* Try to swing head to next node */                                                       \
        if (atomic_compare_exchange_weak(&queue->head, &(uintptr_t){(uintptr_t)head},              \
                                         (uintptr_t)next)) {                                       \
          atomic_fetch_sub(&queue->count, 1);                                                      \
          return head;                                                                             \
        }                                                                                          \
      }                                                                                            \
      /* Retry if CAS failed */                                                                    \
    }                                                                                              \
  }                                                                                                \
                                                                                                   \
  /* Get approximate count of nodes in queue */                                                    \
  static inline size_t queue_name##_count(queue_name##_t *queue) {                                 \
    return atomic_load(&queue->count);                                                             \
  }                                                                                                \
                                                                                                   \
  /* Check if queue appears to be empty */                                                         \
  static inline bool queue_name##_empty(queue_name##_t *queue) {                                   \
    return atomic_load(&queue->head) == (uintptr_t)NULL;                                           \
  }
#endif
