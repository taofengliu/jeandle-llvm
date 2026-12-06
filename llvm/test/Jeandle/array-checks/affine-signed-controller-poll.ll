; REQUIRES: native
; RUN: opt -passes='loop-simplify,lcssa,jeandle-affine-check-versioning' -verify-each -S %s -o %t.versioned
; RUN: FileCheck %s --check-prefix=FLAGS < %t.versioned
; RUN: opt -passes='simplifycfg,loop-simplify,lcssa,safepoint-strip-mining<strip-mining>,verify<jeandle-safepoint-coverage>' -verify-each -S %t.versioned -o %t.mined
; RUN: FileCheck %s --check-prefix=POLL < %t.mined
; RUN: lli %s
; RUN: lli %t.mined

; Only the successful widened endpoint check bounds the signed controller.
; A failing range or overflowing controller continues in the checked loop.
; FLAGS-LABEL: define i32 @down(
; FLAGS: %next.affine.slow = add i32 %i.affine.slow, -2
; FLAGS: %next = add nsw i32 %i, -2
; POLL-LABEL: define i32 @down(
; POLL: loop.affine.slow:
; POLL: call void @jeandle.safepoint_poll()
; POLL: loop:
; POLL-NOT: @jeandle.safepoint_poll
; POLL: br i1
; POLL: loop.outer.latch:
; POLL: call void @jeandle.safepoint_poll()

define void @jeandle.safepoint_poll() noinline { ret void }

define i32 @down(i32 noundef %start, i32 noundef %end, i32 noundef %offset, i32 noundef range(i32 0, -2147483648) %length) "java-method" {
entry:
  %enter = icmp sgt i32 %start, %end
  br i1 %enter, label %pre, label %empty
pre:
  br label %loop
loop:
  %i = phi i32 [ %start, %pre ], [ %next, %body ]
  %count = phi i32 [ 0, %pre ], [ %inc, %body ]
  %index = add i32 %i, %offset
  %ok = icmp ult i32 %index, %length
  br i1 %ok, label %body, label %fail
body:
  %inc = add i32 %count, 1
  %next = add i32 %i, -2
  call void @jeandle.safepoint_poll() [ "deopt"(i32 %next, i32 %inc) ]
  %again = icmp sgt i32 %next, %end
  br i1 %again, label %loop, label %exit
fail:
  %failed = sub i32 -1, %count
  ret i32 %failed
exit:
  ret i32 %inc
empty:
  ret i32 0
}

define i32 @up(i32 noundef %start, i32 noundef %end) {
; FLAGS-LABEL: define i32 @up(
; FLAGS: %next.affine.slow = add i32 %i.affine.slow, 2
; FLAGS: %next = add nsw i32 %i, 2
entry:
  br label %loop
loop:
  %i = phi i32 [ %start, %entry ], [ %next, %body ]
  %index = add i32 %i, -2147483646
  %ok = icmp ult i32 %index, 3
  br i1 %ok, label %body, label %fail
body:
  %next = add i32 %i, 2
  %again = icmp slt i32 %next, %end
  br i1 %again, label %loop, label %exit
fail:
  ret i32 %index
exit:
  ret i32 -1
}

define i32 @main() {
  ; One thousand iterations in the first batch and one in the second.
  %fast = call i32 @down(i32 0, i32 -2002, i32 2000, i32 2001)
  %f = icmp eq i32 %fast, 1001
  ; The third range check fails after two iterations of the slow loop.
  %slow = call i32 @down(i32 0, i32 -10, i32 3, i32 10)
  %s = icmp eq i32 %slow, -3
  ; The first subtraction wraps from INT_MIN+1 to INT_MAX. The next
  ; wrapped index is -2 and must fail, after exactly one successful read.
  %wrap = call i32 @down(i32 -2147483647, i32 -2147483648, i32 2147483647, i32 3)
  %w = icmp eq i32 %wrap, -2
  ; An upward step past INT_MAX produces the valid index 2 before index 4 fails.
  %up = call i32 @up(i32 2147483646, i32 2147483647)
  %u = icmp eq i32 %up, 4
  %ok = and i1 %f, %s
  %wraps = and i1 %u, %w
  %all = and i1 %ok, %wraps
  %err = xor i1 %all, true
  %result = zext i1 %err to i32
  ret i32 %result
}

!java-method-compilation = !{}
