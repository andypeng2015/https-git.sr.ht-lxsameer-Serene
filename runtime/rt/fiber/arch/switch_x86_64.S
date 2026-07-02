/*
 * Serene programming language
 * Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
 *
 * This library is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This library is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with this library.  If not, see <https://www.gnu.org/licenses/>.
 */

/* x86-64 fiber switch and trampoline. On another architecture this assembles
 * to nothing and the sibling switch_<arch>.S supplies srn_fiber_swap/srn_fiber_trampoline
 * instead. The whole runtime source set can then be handed to a cross assembler and only the
 * matching architecture emits symbols.
 */
#if defined(__x86_64__)

        .text

/* Notes to myself:
 * Some of the instructions that I'm sure I'll forget:
 *   subq  $n,%rsp  move rsp down n bytes reserve stack space / realign
 *   addq  $n,%rsp  move rsp up n bytes release that space
 *   stmxcsr m      store MXCSR (32-bit) to m SSE rounding/exception ctl+status
 *   ldmxcsr m      load  MXCSR from m fnstcw  m store x87 control word
 *                  (16-bit) to m   (n = no-wait variant)
 *   fldcw   m      load  x87 control word from m
 *   callq *%r13    push return addr, jump *r13  indirect -> position independent
 *   ud2            undefined instruction -> #UD trap; marks "unreachable"
 *
 * Floating-point control state across a fiber switch.
 *
 * x86-64 has two FP units, each with a control register whose *mode* bits
 * govern how every subsequent FP instruction behaves:
 *   - MXCSR (SSE, 32-bit): rounding mode, the six exception masks, FTZ/DAZ.
 *     SSE carries all scalar float/double arithmetic on x86-64.
 *   - x87 control word (16-bit): rounding mode, precision, exception masks.
 *
 * These modes are part of a fiber's state, not scratch. If a fiber selects,
 * say, round-toward-zero or unmasks divide-by-zero, is switched away from,
 * and later resumed, it must find its control words intact -- otherwise it
 * silently runs with whatever another fiber left set: a quiet numeric
 * correctness bug, no crash. So the switch saves the outgoing fiber's control
 * words and restores the incoming one's, just like the callee-saved GP regs.
 *
 * The System V AMD64 ABI requires this: the *control* bits of MXCSR and the
 * x87 control word are callee-saved (a function must preserve them), so a
 * routine that returns into a different fiber must preserve them too. The FP
 * *data* registers (xmm0-15, st0-7) and MXCSR *status* bits are caller-saved,
 * so the compiler spills them around the call and the switch leaves them be.
 *
 * System V AMD64 ABI: https://gitlab.com/x86-psABIs/x86-64-ABI
 * Bit layouts of MXCSR and the x87 control word Intel 64 and IA-32 Software
 * Developer's Manual:
 *   https://www.intel.com/content/www/us/en/developer/articles/technical/intel-sdm.html
 *
 * Saved/loaded with stmxcsr/ldmxcsr (MXCSR) and fnstcw/fldcw (x87 control
 * word, the `n` is the no-wait store). srn_fiber_ctx_make seeds a fresh fiber
 * with the standard startup environment -- MXCSR 0x1F80 (all exceptions
 * masked, round-to-nearest, FTZ/DAZ off) and x87 control word 0x037F (all
 * masked, extended precision, round-to-nearest) -- so a new fiber begins like
 * a freshly started C program.
 */

/* Saves the current callee-saved state on the current stack, stores rsp into
 * *from, loads rsp from *to, restores, and returns onto *to's stack. The frame
 * laid down here is the exact contract srn_fiber_ctx_make reconstructs. */
      .globl  srn_fiber_swap
      .type   srn_fiber_swap, @function
/* void srn_fiber_swap(srn_fiber_ctx_t *from, srn_fiber_ctx_t *to); */
srn_fiber_swap:
      /* Save the outgoing fiber's callee-saved general-purpose registers onto
       * its current stack. The push order must be the exact reverse of the pops
       * below, and it is the layout srn_fiber_ctx_make fabricates for a fresh  fiber */
      pushq   %rbp
      pushq   %rbx
      pushq   %r12
      pushq   %r13
      pushq   %r14
      pushq   %r15

      /* Also callee-saved per the ABI: the SSE control/status word (MXCSR) and
       * the x87 FPU control word. Reserve a 16-byte slot and stash both --
       * stmxcsr writes 4 bytes at %rsp+0, fnstcw writes 2 bytes at %rsp+8. */
      subq    $16, %rsp           /* MXCSR (4 bytes) + x87 control word (2 bytes) */
      stmxcsr (%rsp)
      fnstcw  8(%rsp)

      /* The switch. After the pushes, %rsp points at the bottom of the outgoing
       * fiber's saved frame -- that one value captures the entire context, so
       * store it into *from. Then load the incoming fiber's saved sp from *to;
       * from this instruction on we are running on the new stack. */
      movq    %rsp, (%rdi)        /* from->sp = rsp */
      movq    (%rsi), %rsp        /* rsp = to->sp   */

      /* Restore the incoming fiber in mirror order: FP control words, drop the
       * 16-byte slot, then pop the GP registers in reverse of the push. For a
       * fiber suspended mid-flight this rebuilds exactly what it had; for a fresh
       * fiber these are the defaults/zeros srn_fiber_ctx_make wrote. */
      ldmxcsr (%rsp)
      fldcw   8(%rsp)
      addq    $16, %rsp
      popq    %r15
      popq    %r14
      popq    %r13
      popq    %r12
      popq    %rbx
      popq    %rbp

      /* Return onto the incoming stack. `ret` pops the return address sitting
       * just above the registers we restored:
       *   - a fiber suspended inside an earlier srn_fiber_swap returns to the
       *     instruction after that call (it simply resumes);
       *   - a brand-new fiber returns into srn_fiber_trampoline, the address
       *     srn_fiber_ctx_make planted in the return-address slot. */
      ret
      .size   srn_fiber_swap, .-srn_fiber_swap

/* srn_fiber_trampoline — first instruction a fresh fiber runs (reached via the
 * fake return address). srn_fiber_ctx_make seeds r13 = fn, r12 = arg. Move arg
 * into the first C argument, realign the stack for the call, and invoke fn(arg).
 * fn must never return; trap if it does. The call is register-indirect, so this
 * is position independent. */
      .globl  srn_fiber_trampoline
      .type   srn_fiber_trampoline, @function
srn_fiber_trampoline:
      /* Move the seeded argument into the first C argument register. */
      movq    %r12, %rdi

      /* Alignment: the ABI wants %rsp ≡ 0 (mod 16) at a `call`. ctx_make made the
       * return-address slot 16-aligned, so after the `ret` that landed us here
       * %rsp ≡ 8 (mod 16) -- exactly the state at a normal function entry.
       * Subtract 8 to realign before calling out. */
      subq    $8, %rsp

      /* Call entry(arg). Register-indirect, so this needs no relocation and stays
       * position independent. entry must never return -- it is expected to
       * srn_fiber_swap away when the fiber yields or finishes. */
      callq   *%r13

      /* Unreachable: if entry returns there is no frame beneath us, so trap
       * rather than fall off the bottom of the stack. */
      ud2
      .size   srn_fiber_trampoline, .-srn_fiber_trampoline

      /* This object needs no executable stack; say so to silence the linker. */
      .section        .note.GNU-stack,"",@progbits

#endif /* __x86_64__ */
