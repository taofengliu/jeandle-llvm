; RUN: opt -passes=loop-vectorize -enable-vplan-native-path -S < %s | FileCheck %s

target datalayout = "e-p:64:64-p3:32:32"

; Explicit vectorization metadata must still respect the GC's scalar oop type.
define void @parallel_copy_refs(ptr %dst, ptr %src, i64 %n) gc "hotspotgc" {
; CHECK-LABEL: define void @parallel_copy_refs(
; CHECK-NOT: vector.body:
; CHECK: ret void
entry:
  br label %loop

loop:
  %i = phi i64 [ 0, %entry ], [ %next, %loop ]
  %sp = getelementptr inbounds ptr addrspace(1), ptr %src, i64 %i
  %dp = getelementptr inbounds ptr addrspace(1), ptr %dst, i64 %i
  %v = load atomic ptr addrspace(1), ptr %sp unordered, align 8, !llvm.access.group !0
  store atomic ptr addrspace(1) %v, ptr %dp unordered, align 8, !llvm.access.group !0
  %next = add nuw i64 %i, 1
  %end = icmp eq i64 %next, %n
  br i1 %end, label %exit, label %loop, !llvm.loop !1

exit:
  ret void
}

define void @outer_fill_refs(ptr %dst, ptr addrspace(3) %v) gc "hotspotgc" {
; CHECK-LABEL: define void @outer_fill_refs(
; CHECK-NOT: vector.body:
; CHECK: ret void
entry:
  br label %outer

outer:
  %i = phi i64 [ 0, %entry ], [ %i.next, %latch ]
  br label %inner

inner:
  %j = phi i64 [ 0, %outer ], [ %j.next, %inner ]
  %dp = getelementptr inbounds [8 x ptr addrspace(3)], ptr %dst, i64 %j, i64 %i
  store ptr addrspace(3) %v, ptr %dp, align 4
  %j.next = add nuw nsw i64 %j, 1
  %end.inner = icmp eq i64 %j.next, 8
  br i1 %end.inner, label %latch, label %inner

latch:
  %i.next = add nuw nsw i64 %i, 1
  %end.outer = icmp eq i64 %i.next, 8
  br i1 %end.outer, label %exit, label %outer, !llvm.loop !5

exit:
  ret void
}

define void @compare_decoded_refs(ptr addrspace(1) %needle, ptr noalias %src, ptr noalias %dst, i64 %n) gc "hotspotgc" {
; CHECK-LABEL: define void @compare_decoded_refs(
; CHECK-NOT: vector.body:
; CHECK: ret void
entry:
  br label %loop

loop:
  %i = phi i64 [0, %entry], [%next, %loop]
  %s = getelementptr i32, ptr %src, i64 %i
  %v = load atomic i32, ptr %s unordered, align 4
  %narrow = inttoptr i32 %v to ptr addrspace(3)
  %wide = addrspacecast ptr addrspace(3) %narrow to ptr addrspace(1)
  %c = icmp eq ptr addrspace(1) %wide, %needle
  %r = zext i1 %c to i32
  %d = getelementptr i32, ptr %dst, i64 %i
  store atomic i32 %r, ptr %d unordered, align 4
  %next = add nuw i64 %i, 1
  %more = icmp ult i64 %next, %n
  br i1 %more, label %loop, label %end, !llvm.loop !5

end:
  ret void
}

!0 = distinct !{}
!1 = distinct !{!1, !2, !3, !4}
!2 = !{!"llvm.loop.parallel_accesses", !0}
!3 = !{!"llvm.loop.vectorize.width", i32 4}
!4 = !{!"llvm.loop.vectorize.enable", i1 true}
!5 = distinct !{!5, !3, !4}
