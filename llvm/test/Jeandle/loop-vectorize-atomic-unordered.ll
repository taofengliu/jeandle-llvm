; RUN: opt -passes='print<access-info>,loop-vectorize' -force-vector-width=4 -force-vector-interleave=1 -S < %s 2>%t | FileCheck %s --check-prefixes=ON,SHARED
; RUN: FileCheck %s --check-prefix=ANALYSIS < %t
; RUN: opt -passes=loop-vectorize -force-vector-width=4 -force-vector-interleave=1 -vectorize-atomic-unordered=false -S < %s | FileCheck %s --check-prefixes=OFF,SHARED

; ANALYSIS: Printing analysis 'Loop Access Analysis' for function 'copy'
; ANALYSIS: Report: read with atomic ordering or volatile read
define void @copy(ptr noalias %dst, ptr noalias %src, i64 %n) {
; ON-LABEL: define void @copy(
; ON: vector.body:
; ON: [[VAL:%.*]] = load <4 x i32>, ptr {{.*}}, align 4
; ON: store <4 x i32> [[VAL]], ptr {{.*}}, align 4
; OFF-LABEL: define void @copy(
; OFF-NOT: vector.body:
; SHARED: loop:
; SHARED: [[VAL:%.*]] = load atomic i32, ptr {{.*}} syncscope("singlethread") unordered, align 4
; SHARED: store atomic i32 [[VAL]], ptr {{.*}} unordered, align 4
entry:
  br label %loop

loop:
  %i = phi i64 [ 0, %entry ], [ %next, %loop ]
  %sp = getelementptr inbounds i32, ptr %src, i64 %i
  %dp = getelementptr inbounds i32, ptr %dst, i64 %i
  %v = load atomic i32, ptr %sp syncscope("singlethread") unordered, align 4
  store atomic i32 %v, ptr %dp unordered, align 4
  %next = add nuw i64 %i, 1
  %end = icmp eq i64 %next, %n
  br i1 %end, label %exit, label %loop

exit:
  ret void
}

define void @scatter(ptr noalias %dst, ptr noalias %src, ptr noalias %indices, i64 %n) {
; ON-LABEL: define void @scatter(
; ON: vector.body:
; ON: load <4 x i32>
; ON-COUNT-4: store atomic i32 {{.*}} syncscope("singlethread") unordered, align 4
; OFF-LABEL: define void @scatter(
; OFF-NOT: vector.body:
; SHARED: loop:
; SHARED: store atomic i32 {{.*}} syncscope("singlethread") unordered, align 4
entry:
  br label %loop

loop:
  %i = phi i64 [ 0, %entry ], [ %next, %loop ]
  %sp = getelementptr inbounds i32, ptr %src, i64 %i
  %v = load i32, ptr %sp, align 4
  %ip = getelementptr inbounds i32, ptr %indices, i64 %i
  %idx = load i32, ptr %ip, align 4
  %dp = getelementptr inbounds i32, ptr %dst, i32 %idx
  store atomic i32 %v, ptr %dp syncscope("singlethread") unordered, align 4
  %next = add nuw i64 %i, 1
  %end = icmp eq i64 %next, %n
  br i1 %end, label %exit, label %loop

exit:
  ret void
}

define void @copy_ordered(ptr noalias %dst, ptr noalias %src, i64 %n) {
; SHARED-LABEL: define void @copy_ordered(
; SHARED-NOT: vector.body:
; SHARED: ret void
entry:
  br label %loop

loop:
  %i = phi i64 [ 0, %entry ], [ %next, %loop ]
  %sp = getelementptr inbounds i32, ptr %src, i64 %i
  %dp = getelementptr inbounds i32, ptr %dst, i64 %i
  %v = load atomic i32, ptr %sp monotonic, align 4
  store atomic i32 %v, ptr %dp unordered, align 4
  %next = add nuw i64 %i, 1
  %end = icmp eq i64 %next, %n
  br i1 %end, label %exit, label %loop

exit:
  ret void
}

define void @fill_volatile(ptr %dst, i64 %n) {
; SHARED-LABEL: define void @fill_volatile(
; SHARED-NOT: vector.body:
; SHARED: ret void
entry:
  br label %loop

loop:
  %i = phi i64 [ 0, %entry ], [ %next, %loop ]
  %dp = getelementptr inbounds i32, ptr %dst, i64 %i
  store atomic volatile i32 0, ptr %dp unordered, align 4
  %next = add nuw i64 %i, 1
  %end = icmp eq i64 %next, %n
  br i1 %end, label %exit, label %loop

exit:
  ret void
}

; Explicit parallel accesses already allow this loop to vectorize in both modes.
define void @parallel_fill(ptr %dst, i64 %n) {
; SHARED-LABEL: define void @parallel_fill(
; SHARED: vector.body:
; SHARED: store <4 x i32>
entry:
  br label %loop

loop:
  %i = phi i64 [ 0, %entry ], [ %next, %loop ]
  %dp = getelementptr inbounds i32, ptr %dst, i64 %i
  store atomic i32 0, ptr %dp unordered, align 4, !llvm.access.group !0
  %next = add nuw i64 %i, 1
  %end = icmp eq i64 %next, %n
  br i1 %end, label %exit, label %loop, !llvm.loop !1

exit:
  ret void
}

!0 = distinct !{}
!1 = distinct !{!1, !2}
!2 = !{!"llvm.loop.parallel_accesses", !0}
