; RUN: opt -passes='function(load-store-vectorizer,instcombine),rewrite-statepoints-for-gc,verify' -S %s | FileCheck %s
; RUN: opt -passes='function(slp-vectorizer,instcombine),rewrite-statepoints-for-gc,verify' -S %s | FileCheck %s

target triple = "x86_64-unknown-linux-gnu"
target datalayout = "e-p:64:64-p3:32:32"

declare void @safepoint()

; Integer vectors hide managed pointers from statepoint liveness. Pointer
; vectors would also place several GC roots in a single stack-map location.
define void @wide(ptr %src, ptr %dst) gc "hotspotgc" {
; CHECK-LABEL: define void @wide(
; CHECK: load atomic ptr addrspace(1), ptr %src
; CHECK: load atomic ptr addrspace(1), ptr %s1
; CHECK: @llvm.experimental.gc.statepoint
; CHECK-SAME: "gc-live"(ptr addrspace(1) {{%.*}}, ptr addrspace(1) {{%.*}})
; CHECK: @llvm.experimental.gc.relocate.p1
; CHECK: @llvm.experimental.gc.relocate.p1
; CHECK: store atomic ptr addrspace(1)
; CHECK: store atomic ptr addrspace(1)
; CHECK: ret void
  %s1 = getelementptr ptr addrspace(1), ptr %src, i64 1
  %d1 = getelementptr ptr addrspace(1), ptr %dst, i64 1
  %a = load atomic ptr addrspace(1), ptr %src unordered, align 16
  %b = load atomic ptr addrspace(1), ptr %s1 unordered, align 8
  call void @safepoint()
  store atomic ptr addrspace(1) %a, ptr %dst unordered, align 16
  store atomic ptr addrspace(1) %b, ptr %d1 unordered, align 8
  ret void
}

define void @narrow(ptr %src, ptr %dst) gc "hotspotgc" {
; CHECK-LABEL: define void @narrow(
; CHECK: load ptr addrspace(3), ptr %src
; CHECK: load ptr addrspace(3), ptr %s1
; CHECK: @llvm.experimental.gc.statepoint
; CHECK-SAME: "gc-live"(ptr addrspace(3) {{%.*}}, ptr addrspace(3) {{%.*}})
; CHECK: @llvm.experimental.gc.relocate.p3
; CHECK: @llvm.experimental.gc.relocate.p3
; CHECK: store ptr addrspace(3)
; CHECK: store ptr addrspace(3)
; CHECK: ret void
  %s1 = getelementptr ptr addrspace(3), ptr %src, i64 1
  %d1 = getelementptr ptr addrspace(3), ptr %dst, i64 1
  %a = load ptr addrspace(3), ptr %src, align 16
  %b = load ptr addrspace(3), ptr %s1, align 4
  call void @safepoint()
  store ptr addrspace(3) %a, ptr %dst, align 16
  store ptr addrspace(3) %b, ptr %d1, align 4
  ret void
}

; The Java heap address space of the memory operand does not constrain
; vectorization of primitive elements.
define void @primitive(ptr addrspace(1) noalias %src, ptr addrspace(1) noalias %dst) gc "hotspotgc" {
; CHECK-LABEL: define void @primitive(
; CHECK: load <2 x i64>, ptr addrspace(1) %src
; CHECK: store <2 x i64> {{.*}}, ptr addrspace(1) %dst
  %s1 = getelementptr i64, ptr addrspace(1) %src, i64 1
  %d1 = getelementptr i64, ptr addrspace(1) %dst, i64 1
  %a = load atomic i64, ptr addrspace(1) %src unordered, align 16
  %b = load atomic i64, ptr addrspace(1) %s1 unordered, align 8
  store atomic i64 %a, ptr addrspace(1) %dst unordered, align 16
  store atomic i64 %b, ptr addrspace(1) %d1 unordered, align 8
  ret void
}

; The same pointer type can still be widened outside HotSpot GC functions.
define void @unmanaged(ptr noalias %src, ptr noalias %dst) {
; CHECK-LABEL: define void @unmanaged(
; CHECK: load <2 x {{(i64|ptr addrspace\(1\))}}>, ptr %src
; CHECK: store <2 x {{(i64|ptr addrspace\(1\))}}> {{.*}}, ptr %dst
  %s1 = getelementptr ptr addrspace(1), ptr %src, i64 1
  %d1 = getelementptr ptr addrspace(1), ptr %dst, i64 1
  %a = load atomic ptr addrspace(1), ptr %src unordered, align 16
  %b = load atomic ptr addrspace(1), ptr %s1 unordered, align 8
  store atomic ptr addrspace(1) %a, ptr %dst unordered, align 16
  store atomic ptr addrspace(1) %b, ptr %d1 unordered, align 8
  ret void
}
