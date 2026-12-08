; RUN: opt -passes=slp-vectorizer -verify-each -S %s | FileCheck %s --check-prefix=SLP
; RUN: opt -passes=load-store-vectorizer -verify-each -S %s | FileCheck %s --check-prefix=LSV

target triple = "x86_64-unknown-linux-gnu"

declare void @may_unwind() memory(none)

define void @store_before_exit(ptr noalias %src, ptr noalias %dst) {
; SLP-LABEL: define void @store_before_exit(
; SLP: store atomic i64 {{.*}}, ptr %dst unordered
; SLP: call void @may_unwind()
; SLP: store atomic i64 {{.*}}, ptr %dst.next unordered
  %src.next = getelementptr i64, ptr %src, i64 1
  %dst.next = getelementptr i64, ptr %dst, i64 1
  %a = load i64, ptr %src, align 16
  %b = load i64, ptr %src.next, align 8
  %x = add i64 %a, 10
  %y = add i64 %b, 10
  store atomic i64 %x, ptr %dst unordered, align 16
  call void @may_unwind()
  store atomic i64 %y, ptr %dst.next unordered, align 8
  ret void
}

define void @scalable(ptr %src, ptr %dst) {
; LSV-LABEL: define void @scalable(
; LSV: [[VAL:%.*]] = load <vscale x 4 x i32>, ptr %src
; LSV: store <vscale x 4 x i32> [[VAL]], ptr %dst
  %v = load <vscale x 4 x i32>, ptr %src, align 4
  store <vscale x 4 x i32> %v, ptr %dst, align 4
  ret void
}
