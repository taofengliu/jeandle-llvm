; RUN: opt -passes=loop-vectorize -enable-vplan-native-path -verify-each -S %s | FileCheck %s --check-prefixes=CHECK,ON
; RUN: opt -passes=loop-vectorize -enable-vplan-native-path -vectorize-atomic-unordered=false -verify-each -S %s | FileCheck %s --check-prefixes=CHECK,OFF

define void @outer_release(ptr %dst, i32 %v) {
; CHECK-LABEL: define void @outer_release(
; CHECK-NOT: vector.body:
; CHECK: store atomic i32 %v, ptr %dp release
entry:
  br label %outer

outer:
  %i = phi i64 [ 0, %entry ], [ %i.next, %latch ]
  br label %inner

inner:
  %j = phi i64 [ 0, %outer ], [ %j.next, %inner ]
  %dp = getelementptr inbounds [8 x i32], ptr %dst, i64 %j, i64 %i
  store atomic i32 %v, ptr %dp release, align 4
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
define void @outer_unordered(ptr %dst, i32 %v) {
; ON-LABEL: define void @outer_unordered(
; ON: call void @llvm.masked.scatter
; OFF-LABEL: define void @outer_unordered(
; OFF-NOT: vector.body:
; OFF: store atomic i32 %v, ptr %dp unordered
entry:
  br label %outer

outer:
  %i = phi i64 [ 0, %entry ], [ %i.next, %latch ]
  br label %inner

inner:
  %j = phi i64 [ 0, %outer ], [ %j.next, %inner ]
  %dp = getelementptr inbounds [8 x i32], ptr %dst, i64 %j, i64 %i
  store atomic i32 %v, ptr %dp unordered, align 4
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
!3 = !{!"llvm.loop.vectorize.width", i32 4}
!4 = !{!"llvm.loop.vectorize.enable", i1 true}
!5 = distinct !{!5, !3, !4}
