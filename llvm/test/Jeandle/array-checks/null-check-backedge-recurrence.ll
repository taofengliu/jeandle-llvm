; REQUIRES: native
; RUN: opt -passes=jeandle-null-check-elimination -verify-each -S %s -o %t
; RUN: lli %s
; RUN: lli %t

@object = global i8 0

; On consecutive nonnull backedges the scalar must advance on every iteration.
define i32 @walk(ptr %first) {
entry:
  %remaining = alloca i32
  store i32 4, ptr %remaining
  br label %check
check:
  %p = phi ptr [ %first, %entry ], [ @object, %latch ]
  %i = phi i32 [ 0, %entry ], [ %next, %latch ]
  %next = add i32 %i, 1
  %ok = icmp ne ptr %p, null
  br i1 %ok, label %body, label %fail
body:
  %value = phi i32 [ %next, %check ]
  %n = load i32, ptr %remaining
  %done = icmp eq i32 %n, 1
  br i1 %done, label %exit, label %latch
latch:
  %dec = sub i32 %n, 1
  store i32 %dec, ptr %remaining
  br label %check
exit:
  ret i32 %value
fail:
  ret i32 -1
}

define i32 @main() {
  %value = call i32 @walk(ptr @object)
  %wrong = icmp ne i32 %value, 4
  %status = zext i1 %wrong to i32
  ret i32 %status
}

!java-method-compilation = !{}
