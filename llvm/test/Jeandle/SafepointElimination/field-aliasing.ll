; RUN: opt -passes='gvn,dse' -verify-each -S %s | FileCheck %s

declare void @jeandle.safepoint_poll()
declare void @unknown()
declare i32 @jeandle.arraylength(ptr addrspace(1)) nounwind willreturn memory(read)

define i1 @ordinary_java_field(ptr addrspace(1) %field) {
; CHECK-LABEL: @ordinary_java_field(
; CHECK: call void @jeandle.safepoint_poll
; CHECK-NOT: load
; CHECK: ret i1 true
  %first = load atomic i32, ptr addrspace(1) %field unordered, align 4, !alias.scope !0
  call void @jeandle.safepoint_poll() [ "deopt"(i32 %first) ]
  %second = load atomic i32, ptr addrspace(1) %field unordered, align 4, !alias.scope !0
  %same = icmp eq i32 %first, %second
  ret i1 %same
}

define i1 @vm_managed_field(ptr addrspace(1) %field) {
; CHECK-LABEL: @vm_managed_field(
; CHECK: call void @jeandle.safepoint_poll
; CHECK: load atomic i32
; CHECK: ret i1 %same
  %first = load atomic i32, ptr addrspace(1) %field unordered, align 4
  call void @jeandle.safepoint_poll() [ "deopt"(i32 %first) ]
  %second = load atomic i32, ptr addrspace(1) %field unordered, align 4
  %same = icmp eq i32 %first, %second
  ret i1 %same
}

define i1 @mutating_call(ptr addrspace(1) %field) {
; CHECK-LABEL: @mutating_call(
; CHECK: call void @unknown
; CHECK: load atomic i32
; CHECK: ret i1 %same
  %first = load atomic i32, ptr addrspace(1) %field unordered, align 4, !alias.scope !0
  call void @unknown() [ "deopt"(i32 %first) ]
  %second = load atomic i32, ptr addrspace(1) %field unordered, align 4, !alias.scope !0
  %same = icmp eq i32 %first, %second
  ret i1 %same
}

define i1 @immutable_length(ptr addrspace(1) %array) {
; CHECK-LABEL: @immutable_length(
; CHECK: call void @jeandle.safepoint_poll
; CHECK-NOT: call i32 @jeandle.arraylength
; CHECK: ret i1 true
  %first = call i32 @jeandle.arraylength(ptr addrspace(1) %array)
  call void @jeandle.safepoint_poll() [ "deopt"(i32 %first) ]
  %second = call i32 @jeandle.arraylength(ptr addrspace(1) %array)
  %same = icmp eq i32 %first, %second
  ret i1 %same
}

define void @deopt_observes_store(ptr addrspace(1) %field) {
; CHECK-LABEL: @deopt_observes_store(
; CHECK: store i32 1
; CHECK: call void @jeandle.safepoint_poll
; CHECK: store i32 2
  store i32 1, ptr addrspace(1) %field, align 4, !alias.scope !0
  call void @jeandle.safepoint_poll() [ "deopt"(ptr addrspace(1) %field) ]
  store i32 2, ptr addrspace(1) %field, align 4, !alias.scope !0
  ret void
}

!0 = !{!1}
!1 = !{!"jeandle.java.field", !2}
!2 = !{!"jeandle.java.field"}
!java-method-compilation = !{}
