; RUN: opt -passes='jeandle-check-preparation,simplifycfg' -verify-each -S %s | FileCheck %s

declare i1 @jeandle.argument.null.profile(ptr addrspace(1), i1, i32, i1) nounwind willreturn memory(inaccessiblemem: readwrite)
declare i32 @llvm.experimental.deoptimize.i32(...)

; Inlining can replace the argument with a constant after the profile marker
; was emitted. The constant needs no revocable guard.
define i32 @inlined_constant() {
; CHECK-LABEL: @inlined_constant(
; CHECK-NEXT: entry:
; CHECK-NEXT: ret i32 1
entry:
  %profile = call i1 @jeandle.argument.null.profile(ptr addrspace(1) null, i1 true, i32 4, i1 true)
  br i1 %profile, label %body, label %deopt
body:
  ret i32 1
deopt:
  %r = call i32 (...) @llvm.experimental.deoptimize.i32(i32 -1) [ "deopt"() ]
  ret i32 %r
}

!java-method-compilation = !{}
