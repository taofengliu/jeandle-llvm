//===- SafepointAA.cpp - Safepoint memory effects
//--------------------------===//
//
// Copyright (c) 2026, the Jeandle-LLVM Authors. All Rights Reserved.
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM
// Exceptions. See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

#include "llvm/Analysis/Jeandle/SafepointAA.h"
#include "llvm/IR/Instructions.h"
#include "llvm/IR/Jeandle/Metadata.h"
#include "llvm/IR/MDBuilder.h"
#include "llvm/IR/Module.h"

using namespace llvm;
using namespace llvm::jeandle;

AnalysisKey SafepointAA::Key;

static bool isCallTo(const CallBase *Call, StringRef Name) {
  const Function *Callee = Call->getCalledFunction();
  return Callee && Callee->getName() == Name;
}

static bool isJavaPoll(const CallBase *Call) {
  return isCallTo(Call, "jeandle.safepoint_poll") &&
         Call->getModule()->getNamedMetadata(
             jeandle::Metadata::JavaMethodCompilation);
}

ModRefInfo SafepointAAResult::getModRefInfo(const CallBase *Call,
                                            const MemoryLocation &Loc,
                                            AAQueryInfo &) {
  if (!Loc.AATags.Scope || !isJavaPoll(Call))
    return ModRefInfo::ModRef;

  // A poll observes earlier stores for deoptimization. Before JavaOp
  // lowering it can share ordinary Java field reads across the continuation
  // edge. Unclassified memory can still be modified by the VM or GC.
  MDBuilder MDB(Call->getContext());
  auto *Domain = MDB.createAliasScopeDomain(Metadata::JavaFieldAccess);
  auto *Scope = MDB.createAliasScope(Metadata::JavaFieldAccess, Domain);
  for (const MDOperand &Op : Loc.AATags.Scope->operands())
    if (Op.get() == Scope)
      return ModRefInfo::Ref;
  return ModRefInfo::ModRef;
}

ModRefInfo SafepointAAResult::getModRefInfo(const CallBase *Call1,
                                            const CallBase *Call2,
                                            AAQueryInfo &) {
  // Both operations can observe an existing array's length. The arraylength
  // JavaOp only reads that immutable location, so the calls do not interfere.
  if ((isJavaPoll(Call1) && isCallTo(Call2, "jeandle.arraylength")) ||
      (isJavaPoll(Call2) && isCallTo(Call1, "jeandle.arraylength")))
    return ModRefInfo::NoModRef;
  return ModRefInfo::ModRef;
}
