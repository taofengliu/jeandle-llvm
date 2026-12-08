//===- VectorRoots.h - HotSpot vector root relocation -----------*- C++ -*-===//
//
// Copyright (c) 2026, the Jeandle-LLVM Authors. All Rights Reserved.
// Part of the Jeandle-LLVM project, under the Apache License v2.0 with LLVM
// Exceptions. See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

#ifndef LLVM_LIB_TRANSFORMS_SCALAR_JEANDLE_VECTORROOTS_H
#define LLVM_LIB_TRANSFORMS_SCALAR_JEANDLE_VECTORROOTS_H

namespace llvm {
class GCStatepointInst;

namespace jeandle {
void scalarizeVectorRoots(GCStatepointInst *SP);
} // namespace jeandle
} // namespace llvm

#endif
