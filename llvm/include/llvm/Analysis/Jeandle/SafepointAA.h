//===- SafepointAA.h - Safepoint memory effects -----------------*- C++ -*-===//
//
// Copyright (c) 2026, the Jeandle-LLVM Authors. All Rights Reserved.
//
// Part of the Jeandle-LLVM project, under the Apache License v2.0 with LLVM
// Exceptions. See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

#ifndef LLVM_ANALYSIS_JEANDLE_SAFEPOINTAA_H
#define LLVM_ANALYSIS_JEANDLE_SAFEPOINTAA_H

#include "llvm/Analysis/AliasAnalysis.h"

namespace llvm::jeandle {

class SafepointAAResult : public AAResultBase {
public:
  bool invalidate(Function &, const PreservedAnalyses &,
                  FunctionAnalysisManager::Invalidator &) {
    return false;
  }

  LLVM_ABI ModRefInfo getModRefInfo(const CallBase *Call,
                                    const MemoryLocation &Loc, AAQueryInfo &);
  LLVM_ABI ModRefInfo getModRefInfo(const CallBase *Call1,
                                    const CallBase *Call2, AAQueryInfo &);
};

class SafepointAA : public AnalysisInfoMixin<SafepointAA> {
  friend AnalysisInfoMixin<SafepointAA>;
  LLVM_ABI static AnalysisKey Key;

public:
  using Result = SafepointAAResult;
  Result run(Function &, FunctionAnalysisManager &) { return Result(); }
};

} // namespace llvm::jeandle

#endif
