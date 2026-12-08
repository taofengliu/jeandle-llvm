; RUN: opt -passes='rewrite-statepoints-for-gc,function(jeandle-narrow-oop-marker),verify' -spp-rematerialization-threshold=0 -S %s | FileCheck %s

declare void @safepoint()
declare i32 @personality(...)
declare void @consume(<2 x ptr addrspace(1)>, ptr addrspace(1))

; A vector may survive a safepoint when several scalar references are packed
; for reuse by vector comparisons. Each HotSpot stack-map location holds one
; oop, including when the packed values are compressed.
define <2 x ptr addrspace(3)> @narrow_pair(ptr addrspace(3) %a, ptr addrspace(3) %b) "use-compressed-oops" gc "hotspotgc" {
; CHECK-LABEL: @narrow_pair(
; CHECK: @llvm.experimental.gc.statepoint
; CHECK-SAME: "gc-live"(ptr addrspace(3) %a, ptr addrspace(3) %b
; CHECK-SAME: "deopt"(i64 0, i32 -1, i32 -1, i64 [[MARK:[0-9]+]], ptr addrspace(3) %a, i64 [[MARK]], ptr addrspace(3) %b)
; CHECK-NOT: gc.relocate.v
; CHECK: @llvm.experimental.gc.relocate.p3
; CHECK: @llvm.experimental.gc.relocate.p3
; CHECK-NOT: gc.relocate.v
; CHECK: ret <2 x ptr addrspace(3)>
  %p0 = insertelement <2 x ptr addrspace(3)> poison, ptr addrspace(3) %a, i32 0
  %p1 = insertelement <2 x ptr addrspace(3)> %p0, ptr addrspace(3) %b, i32 1
  call void @safepoint()
  ret <2 x ptr addrspace(3)> %p1
}

define void @invoke_derived(<2 x ptr addrspace(1)> %base, ptr addrspace(1) %scalar, <2 x i64> %offsets) gc "hotspotgc" personality ptr @personality {
; CHECK-LABEL: @invoke_derived(
; CHECK: invoke token
; CHECK-SAME: "gc-live"(ptr addrspace(1)
; CHECK-NOT: gc.relocate.v
; CHECK: normal:
; CHECK: @llvm.experimental.gc.relocate.p1(token {{%.*}}, i32 3, i32 0)
; CHECK: @llvm.experimental.gc.relocate.p1(token {{%.*}}, i32 4, i32 1)
; CHECK: @llvm.experimental.gc.relocate.p1(token {{%.*}}, i32 2, i32 2)
; CHECK-NOT: gc.relocate.v
; CHECK: @consume
; CHECK: unwind:
; CHECK: @llvm.experimental.gc.relocate.p1(token {{%.*}}, i32 3, i32 0)
; CHECK: @llvm.experimental.gc.relocate.p1(token {{%.*}}, i32 4, i32 1)
; CHECK: @llvm.experimental.gc.relocate.p1(token {{%.*}}, i32 2, i32 2)
; CHECK-NOT: gc.relocate.v
; CHECK: @consume
  %p = getelementptr i8, <2 x ptr addrspace(1)> %base, <2 x i64> %offsets
  invoke void @safepoint() to label %normal unwind label %unwind
normal:
  call void @consume(<2 x ptr addrspace(1)> %p, ptr addrspace(1) %scalar) "gc-leaf-function"
  ret void
unwind:
  %lp = landingpad token cleanup
  call void @consume(<2 x ptr addrspace(1)> %p, ptr addrspace(1) %scalar) "gc-leaf-function"
  resume token %lp
}
