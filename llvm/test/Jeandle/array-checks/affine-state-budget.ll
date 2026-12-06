; RUN: opt -passes='loop-simplify,lcssa,jeandle-affine-check-versioning' -verify-each -S %s | FileCheck %s --check-prefix=SMALL
; RUN: %python -c "import sys; print(open(sys.argv[1]).read().replace('i32 42', ', '.join(['i32 42'] * 2050)))" %s > %t.ll
; RUN: opt -passes='loop-simplify,lcssa,jeandle-affine-check-versioning' -verify-each -S %t.ll | FileCheck %s --check-prefix=LARGE
;
; Two polls together can carry a large inlined frame even in a tiny loop.
; SMALL-LABEL: define void @walk(
; SMALL: affine.check:
; SMALL: loop.affine.slow:
; LARGE-LABEL: define void @walk(
; LARGE-NOT: affine.
; LARGE: %ok = icmp ult
; LARGE: br i1 %ok, label %body, label %fail
; LARGE-NOT: affine.

declare void @jeandle.safepoint_poll()

define void @walk(i32 noundef %end, i32 noundef %offset) {
entry:
  %enter = icmp sgt i32 %end, 0
  br i1 %enter, label %preheader, label %exit
preheader:
  br label %loop
loop:
  %i = phi i32 [ 0, %preheader ], [ %next, %body ]
  %scaled = mul i32 %i, 3
  %index = add i32 %scaled, %offset
  %ok = icmp ult i32 %index, 1024
  br i1 %ok, label %body, label %fail
body:
  call void @jeandle.safepoint_poll() [ "deopt"(i32 42) ]
  call void @jeandle.safepoint_poll() [ "deopt"(i32 42) ]
  %next = add i32 %i, 1
  %again = icmp slt i32 %next, %end
  br i1 %again, label %loop, label %exit
fail:
  ret void
exit:
  ret void
}

!java-method-compilation = !{}
