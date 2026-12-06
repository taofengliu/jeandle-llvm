; RUN: opt -verify-each -jeandle-verify-safepoint-coverage=fatal \
; RUN:   -passes='verify<jeandle-safepoint-coverage>,safepoint-poll-elimination<loop-deletion-prep>,verify<jeandle-safepoint-coverage>' \
; RUN:   -S %s | FileCheck %s
; RUN: opt -verify-each -jeandle-verify-safepoint-coverage=fatal \
; RUN:   -passes='safepoint-strip-mining<strip-mining>,verify<jeandle-safepoint-coverage>' \
; RUN:   -S %s | FileCheck %s --check-prefix=STRIP

declare hotspotcc void @jeandle.safepoint_poll()
declare void @callback()

; On the left arm, the finite inner loop is the only safepoint on the
; enclosing loop's backedge path. The right arm reaches a guaranteed call.
define void @disjoint_call_and_poll(i1 %left) "java-method" {
entry:
  br label %outer
outer:
  br i1 %left, label %inner.ph, label %right
inner.ph:
  br label %inner
inner:
  %i = phi i32 [ 0, %inner.ph ], [ %next, %inner ]
  %next = add nuw nsw i32 %i, 1
  call hotspotcc void @jeandle.safepoint_poll() [ "deopt"(i32 %next) ]
  %cont = icmp ult i32 %next, 2002
  br i1 %cont, label %inner, label %inner.exit
inner.exit:
  br label %latch
right:
  call void @callback() [ "deopt"() ]
  br label %latch
latch:
  br label %outer
}
; CHECK-LABEL: @disjoint_call_and_poll(
; CHECK:       inner:
; CHECK:       call hotspotcc void @jeandle.safepoint_poll()
; CHECK:       right:
; CHECK:       call void @callback()
; STRIP-LABEL: @disjoint_call_and_poll(
; STRIP:       inner:
; STRIP:       call hotspotcc void @jeandle.safepoint_poll() [ "deopt"(i32 %next) ]
; STRIP:       right:

; Both sibling loops run on each backedge. The deletion plans must agree on
; which poll covers that edge, even though either loop could be deleted alone.
define void @sequential_siblings() "java-method" {
entry:
  br label %outer
outer:
  br label %first
first:
  %i = phi i32 [ 0, %outer ], [ %inext, %first ]
  %inext = add nuw nsw i32 %i, 1
  call hotspotcc void @jeandle.safepoint_poll() [ "deopt"(i32 %inext) ]
  %more = icmp ult i32 %inext, 2
  br i1 %more, label %first, label %next.ph
next.ph:
  br label %second
second:
  %j = phi i32 [ 0, %next.ph ], [ %jnext, %second ]
  %jnext = add nuw nsw i32 %j, 1
  call hotspotcc void @jeandle.safepoint_poll() [ "deopt"(i32 %jnext) ]
  %again = icmp ult i32 %jnext, 2
  br i1 %again, label %second, label %latch
latch:
  br label %outer
}
; CHECK-LABEL: @sequential_siblings(
; CHECK-NOT:   call hotspotcc void @jeandle.safepoint_poll()
; CHECK:       second:
; CHECK:       call hotspotcc void @jeandle.safepoint_poll()
; CHECK-NOT:   call hotspotcc void @jeandle.safepoint_poll()
; CHECK:       br label %outer

; Each of the two outer latches guarantees a call after the inner loop.
; Checking both paths allows the empty inner loop to disappear.
define void @covered_latches(i1 %left) "java-method" {
entry:
  br label %outer
outer:
  br label %inner
inner:
  %i = phi i32 [ 0, %outer ], [ %next, %inner ]
  %next = add nuw nsw i32 %i, 1
  call hotspotcc void @jeandle.safepoint_poll() [ "deopt"(i32 %next) ]
  %cont = icmp ult i32 %next, 2
  br i1 %cont, label %inner, label %split
split:
  br i1 %left, label %latch.a, label %latch.b
latch.a:
  call void @callback() [ "deopt"() ]
  br label %outer
latch.b:
  call void @callback() [ "deopt"() ]
  br label %outer
}
; CHECK-LABEL: @covered_latches(
; CHECK-NOT:   call hotspotcc void @jeandle.safepoint_poll()
; CHECK:       latch.a:
; CHECK-NEXT:  call void @callback()
; CHECK:       latch.b:
; CHECK-NEXT:  call void @callback()

!java-method-compilation = !{}
