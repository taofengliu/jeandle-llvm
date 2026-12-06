; RUN: opt -passes='safepoint-poll-elimination<loop-deletion-prep>' \
; RUN:   -jeandle-verify-safepoint-coverage=warn -S %s 2> %t | FileCheck %s
; RUN: FileCheck %s --check-prefix=DIAG --implicit-check-not='SafepointCoverageVerifier:' < %t

declare hotspotcc void @jeandle.safepoint_poll()
declare void @callback()

; A deliberately uncovered right arm lets us observe the postcondition check
; when deleting an empty loop from the independently call-covered left arm.
define void @affected(i1 %left) "java-method" {
entry:
  br label %outer
outer:
  br i1 %left, label %inner.ph, label %latch
inner.ph:
  br label %inner
inner:
  %iv = phi i32 [ 0, %inner.ph ], [ %next, %inner ]
  call hotspotcc void @jeandle.safepoint_poll()
  %next = add nuw nsw i32 %iv, 1
  %more = icmp ult i32 %next, 2
  br i1 %more, label %inner, label %inner.exit
inner.exit:
  call void @callback() [ "deopt"() ]
  br label %latch
latch:
  br label %outer
}
; CHECK-LABEL: @affected(
; CHECK-NOT:   call hotspotcc void @jeandle.safepoint_poll()
; CHECK:       call void @callback()
; DIAG: SafepointCoverageVerifier: loop with header 'outer' in function 'affected' has an uncovered backedge path

; Deleting the finite top-level loop cannot affect an independent loop.
define void @unaffected(i1 %left) "java-method" {
entry:
  br i1 %left, label %short.ph, label %other
short.ph:
  br label %short
short:
  %iv = phi i32 [ 0, %short.ph ], [ %next, %short ]
  call hotspotcc void @jeandle.safepoint_poll()
  %next = add nuw nsw i32 %iv, 1
  %more = icmp ult i32 %next, 2
  br i1 %more, label %short, label %exit
other:
  br label %other
exit:
  ret void
}
; CHECK-LABEL: @unaffected(
; CHECK-NOT:   call hotspotcc void @jeandle.safepoint_poll()
; CHECK:       other:
; CHECK-NEXT:  br label %other

!java-method-compilation = !{}
