; RUN: opt -passes=loop-idiom-vectorize -mtriple=aarch64 -mattr=+sve2 -verify-each -S < %s | FileCheck %s
; RUN: opt -passes=loop-idiom-vectorize -mtriple=aarch64 -mattr=+sve2 -vectorize-atomic-unordered=false -S < %s | FileCheck %s --check-prefix=OFF

define i32 @compare_bytes(ptr %a, ptr %b, i32 %n) {
; CHECK-LABEL: define i32 @compare_bytes(
; CHECK: mismatch_vec_loop:
; CHECK-COUNT-2: call <vscale x 16 x i8> @llvm.masked.load
; CHECK: mismatch_loop:
; CHECK-NOT: br i1
; CHECK: load atomic i8, ptr {{.*}} syncscope("singlethread") unordered, align 1
; CHECK-NOT: br i1
; CHECK: load atomic i8, ptr {{.*}} unordered, align 1
; CHECK-NEXT: {{%.*}} = icmp eq i8
; OFF-LABEL: define i32 @compare_bytes(
; OFF-NOT: mismatch_vec_loop:
; OFF: ret i32
entry:
  br label %header

header:
  %i = phi i32 [ 0, %entry ], [ %next, %body ]
  %next = add i32 %i, 1
  %done = icmp eq i32 %next, %n
  br i1 %done, label %end, label %body

body:
  %idx = zext i32 %next to i64
  %pa = getelementptr inbounds i8, ptr %a, i64 %idx
  %va = load atomic i8, ptr %pa syncscope("singlethread") unordered, align 1
  %pb = getelementptr inbounds i8, ptr %b, i64 %idx
  %vb = load atomic i8, ptr %pb unordered, align 1
  %eq = icmp eq i8 %va, %vb
  br i1 %eq, label %header, label %end

end:
  %res = phi i32 [ %next, %body ], [ %next, %header ]
  ret i32 %res
}

define ptr @find_first_of(ptr %search_start, ptr %search_end, ptr %needle_start, ptr %needle_end) {
; CHECK-LABEL: define ptr @find_first_of(
; CHECK-COUNT-2: call <vscale x 16 x i8> @llvm.masked.load
; CHECK: call <vscale x 16 x i1> @llvm.experimental.vector.match
; CHECK: scalar_preheader:
; CHECK: load atomic i8, ptr {{.*}} unordered, align 1
; CHECK: load atomic i8, ptr {{.*}} unordered, align 1
; OFF-LABEL: define ptr @find_first_of(
; OFF-NOT: @llvm.experimental.vector.match
; OFF: ret ptr
entry:
  %search_test = icmp eq ptr %search_start, %search_end
  %needle_test = icmp eq ptr %needle_start, %needle_end
  %combined_test = or i1 %search_test, %needle_test
  br i1 %combined_test, label %exit, label %header

header:
  %search_ptr = phi ptr [ %search_next, %search_check ], [ %search_start, %entry ]
  %search_load = load atomic i8, ptr %search_ptr unordered, align 1
  br label %match_check

needle_check:
  %needle_next = getelementptr inbounds i8, ptr %needle_ptr, i64 1
  %needle_cmp = icmp eq ptr %needle_next, %needle_end
  br i1 %needle_cmp, label %search_check, label %match_check

match_check:
  %needle_ptr = phi ptr [ %needle_start, %header ], [ %needle_next, %needle_check ]
  %needle_load = load atomic i8, ptr %needle_ptr unordered, align 1
  %match_cmp = icmp eq i8 %search_load, %needle_load
  br i1 %match_cmp, label %exit, label %needle_check

search_check:
  %search_next = getelementptr inbounds i8, ptr %search_ptr, i64 1
  %search_cmp = icmp eq ptr %search_next, %search_end
  br i1 %search_cmp, label %exit, label %header

exit:
  %res = phi ptr [ %search_end, %entry ], [ %search_ptr, %match_check ], [ %search_end, %search_check ]
  ret ptr %res
}
