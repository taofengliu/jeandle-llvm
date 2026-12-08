; RUN: opt -passes=slp-vectorizer -S %s | FileCheck %s --check-prefixes=WIDE,BARRIER
; RUN: opt -passes=slp-vectorizer -vectorize-atomic-unordered=false -S %s | FileCheck %s --check-prefix=SCALAR
; RUN: opt -passes=load-store-vectorizer -vectorize-atomic-unordered -S %s | FileCheck %s --check-prefixes=WIDE,BARRIER,DUP
; RUN: opt -passes=load-store-vectorizer -vectorize-atomic-unordered=false -S %s | FileCheck %s --check-prefix=SCALAR
; RUN: opt -passes=vector-combine -vectorize-atomic-unordered -S %s | FileCheck %s --check-prefix=COMBINE
; RUN: opt -passes=vector-combine -vectorize-atomic-unordered=false -S %s | FileCheck %s --check-prefix=NOCOMBINE

target triple = "x86_64-unknown-linux-gnu"

define void @copy(ptr noalias %src, ptr noalias %dst) {
; WIDE-LABEL: @copy(
; WIDE: load <2 x i64>, ptr %src
; WIDE: store <2 x i64> {{.*}}, ptr %dst
; SCALAR-LABEL: @copy(
; SCALAR: load atomic i64, ptr %src unordered
; SCALAR: load atomic i64, ptr %s1 unordered
; SCALAR: store atomic i64 {{.*}}, ptr %dst unordered
; SCALAR: store atomic i64 {{.*}}, ptr %d1 unordered
  %s1 = getelementptr i64, ptr %src, i64 1
  %d1 = getelementptr i64, ptr %dst, i64 1
  %a = load atomic i64, ptr %src unordered, align 16
  %b = load atomic i64, ptr %s1 unordered, align 8
  store atomic i64 %a, ptr %dst unordered, align 16
  store atomic i64 %b, ptr %d1 unordered, align 8
  ret void
}

; An acquire separates the loads even when its pointer cannot alias either.
define void @acquire_barrier(ptr noalias %src, ptr noalias %dst, ptr noalias %flag) {
; BARRIER-LABEL: @acquire_barrier(
; BARRIER: load atomic i64, ptr %src unordered
; BARRIER: load atomic i32, ptr %flag acquire
; BARRIER: load atomic i64, ptr %s1 unordered
  %s1 = getelementptr i64, ptr %src, i64 1
  %d1 = getelementptr i64, ptr %dst, i64 1
  %a = load atomic i64, ptr %src unordered, align 16
  %f = load atomic i32, ptr %flag acquire, align 4
  %b = load atomic i64, ptr %s1 unordered, align 8
  store atomic i64 %a, ptr %dst unordered, align 16
  store atomic i64 %b, ptr %d1 unordered, align 8
  ret void
}

define void @rmw_barrier(ptr noalias %dst, ptr noalias %flag) {
; BARRIER-LABEL: @rmw_barrier(
; BARRIER: store atomic i64 1, ptr %dst unordered
; BARRIER: atomicrmw add ptr %flag, i32 1 acq_rel
; BARRIER: store atomic i64 2, ptr %d1 unordered
  %d1 = getelementptr i64, ptr %dst, i64 1
  store atomic i64 1, ptr %dst unordered, align 16
  %f = atomicrmw add ptr %flag, i32 1 acq_rel
  store atomic i64 2, ptr %d1 unordered, align 8
  ret void
}

; Coalescing duplicate loads has no vector result.
define i64 @duplicate_loads(ptr %src) {
; DUP-LABEL: @duplicate_loads(
; DUP-COUNT-2: load atomic i64, ptr %src unordered
  %a = load atomic i64, ptr %src unordered, align 8
  %b = load atomic i64, ptr %src unordered, align 8
  %sum = add i64 %a, %b
  ret i64 %sum
}

define <4 x float> @insert_loaded_lane(ptr align 16 dereferenceable(16) %src) {
; COMBINE-LABEL: @insert_loaded_lane(
; COMBINE-NOT: load atomic
; COMBINE: load <4 x float>, ptr %src
; COMBINE-NOT: load atomic
; COMBINE: ret <4 x float>
; NOCOMBINE-LABEL: @insert_loaded_lane(
; NOCOMBINE: load atomic float, ptr %src unordered
  %a = load atomic float, ptr %src unordered, align 4
  %r = insertelement <4 x float> poison, float %a, i32 0
  ret <4 x float> %r
}
