//===- VectorRoots.cpp - HotSpot vector root relocation -------------------===//
//
// Copyright (c) 2026, the Jeandle-LLVM Authors. All Rights Reserved.
// Part of the Jeandle-LLVM project, under the Apache License v2.0 with LLVM
// Exceptions. See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

#include "VectorRoots.h"
#include "llvm/ADT/STLExtras.h"
#include "llvm/ADT/SmallVector.h"
#include "llvm/Analysis/VectorUtils.h"
#include "llvm/IR/IRBuilder.h"
#include "llvm/IR/Statepoint.h"

using namespace llvm;

/// HotSpot's OopMap describes individual roots. Expose the lanes of live
/// pointer vectors to the collector, then rebuild each vector from relocated
/// pointers on the normal and exceptional paths.
void llvm::jeandle::scalarizeVectorRoots(GCStatepointInst *SP) {
  if (none_of(SP->gc_live(),
              [](Value *V) { return V->getType()->isVectorTy(); }))
    return;

  IRBuilder<> B(SP);
  SmallVector<Value *> Roots;
  SmallVector<unsigned> Offsets;
  for (Value *V : SP->gc_live()) {
    Offsets.push_back(Roots.size());
    auto *VT = dyn_cast<FixedVectorType>(V->getType());
    if (!VT) {
      Roots.push_back(V);
      continue;
    }
    for (unsigned Lane = 0; Lane < VT->getNumElements(); ++Lane) {
      Value *Elt = findScalarElement(V, Lane);
      if (!Elt)
        Elt = B.CreateExtractElement(V, Lane);
      else if (isa<UndefValue>(Elt))
        Elt = ConstantPointerNull::get(cast<PointerType>(VT->getElementType()));
      Roots.push_back(Elt);
    }
  }

  // Read all old indices before replacing the gc-live bundle. An invoke may
  // have relocates attached to its landingpad as well as to the statepoint.
  for (const GCRelocateInst *R : SP->getGCRelocates()) {
    auto *Reloc = const_cast<GCRelocateInst *>(R);
    unsigned Base = Offsets[Reloc->getBasePtrIndex()];
    unsigned Derived = Offsets[Reloc->getDerivedPtrIndex()];
    auto *VT = dyn_cast<FixedVectorType>(Reloc->getType());
    if (!VT) {
      Reloc->setArgOperand(1, B.getInt32(Base));
      Reloc->setArgOperand(2, B.getInt32(Derived));
      continue;
    }

    B.SetInsertPoint(Reloc);
    auto *Token = cast<Instruction>(Reloc->getArgOperand(0));
    bool VectorBase = Reloc->getBasePtr()->getType()->isVectorTy();
    Value *Rebuilt = PoisonValue::get(VT);
    for (unsigned Lane = 0; Lane < VT->getNumElements(); ++Lane) {
      CallInst *Elt = B.CreateGCRelocate(Token, VectorBase ? Base + Lane : Base,
                                         Derived + Lane, VT->getElementType());
      Elt->setCallingConv(Reloc->getCallingConv());
      Rebuilt = B.CreateInsertElement(Rebuilt, Elt, Lane);
    }
    Reloc->replaceAllUsesWith(Rebuilt);
    Reloc->eraseFromParent();
  }

  auto *New = CallBase::Create(SP, OperandBundleDef("gc-live", Roots),
                               SP->getIterator());
  New->takeName(SP);
  SP->replaceAllUsesWith(New);
  SP->eraseFromParent();
}
