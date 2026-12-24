// Names for generic classes that iOS 16 cannot name.
//
// The Objective-C runtime asks Swift for the name of a generic class when something wants it first: NSStringFromClass, which UIKit
// calls for every view controller. Swift 5.7 and 5.8 write the type down from its metadata, and do not check whether that worked:
// with a type they have no way to write, like `any Collection<Int>`, a null pointer ends the app (Claude on an iPad with iOS 16.2,
// for a hosting controller). Newer versions make up a name then ("emergency name"). So does this, and leaves all others alone.
#include "swift/Runtime/Metadata.h"
#include "swift/ABI/Metadata.h"
#include <cstdio>
#include <cstdlib>
#include <objc/runtime.h>

using namespace swift;

namespace {

bool nameable(const Metadata *type, unsigned depth);

bool argumentsNameable(const Metadata *type, const TypeContextDescriptor *description, unsigned depth) {
  if (!description || !description->isGeneric()) return true;
  auto generics = description->getGenericContext();
  auto &header = generics->getGenericContextHeader();
  if (header.Flags.hasTypePacks() || header.Flags.hasValues()) return false;     // Swift 5.9 and 6.2
  auto arguments = description->getGenericArguments(type);
  if (!arguments) return true;
  size_t next = 0;
  for (auto &parameter : generics->getGenericParams()) {
    if (parameter.getKind() != GenericParamKind::Type) return false;
    if (parameter.hasKeyArgument() && !nameable(arguments[next++], depth + 1)) return false;
  }
  return true;
}

// Mirrors the switch of _swift_buildDemanglingForMetadata in Swift 5.7.
bool nameable(const Metadata *type, unsigned depth) {
  if (!type) return false;
  if (depth > 64) return true;
  switch (type->getKind()) {
  case MetadataKind::Class: {
    auto cls = static_cast<const ClassMetadata *>(type);
    while (cls && cls->isTypeMetadata() && cls->isArtificialSubclass()) cls = cls->Superclass;
    return !cls || !cls->isTypeMetadata() || argumentsNameable(cls, cls->getDescription(), depth);
  }
  case MetadataKind::Struct:
  case MetadataKind::Enum:
  case MetadataKind::Optional:
    return argumentsNameable(type, static_cast<const ValueMetadata *>(type)->getDescription(), depth);
  case MetadataKind::Metatype:
    return nameable(static_cast<const MetatypeMetadata *>(type)->InstanceType, depth + 1);
  case MetadataKind::ExistentialMetatype:
    return nameable(static_cast<const ExistentialMetatypeMetadata *>(type)->InstanceType, depth + 1);
  case MetadataKind::Tuple: {
    auto tuple = static_cast<const TupleTypeMetadata *>(type);
    for (size_t i = 0; i < tuple->NumElements; i++)
      if (!nameable(tuple->getElement(i).Type, depth + 1)) return false;
    return true;
  }
  case MetadataKind::Function: {
    auto function = static_cast<const FunctionTypeMetadata *>(type);
    for (unsigned i = 0; i < function->getNumParameters(); i++)
      if (!nameable(function->getParameter(i), depth + 1)) return false;
    return nameable(function->ResultType, depth + 1) && (!function->hasGlobalActor() || nameable(function->getGlobalActor(), depth + 1));
  }
  case MetadataKind::ExtendedExistential:
    return false;
  default:
    return true;
  }
}

objc_hook_lazyClassNamer original;

const char *nameOf(Class cls) {
  auto type = reinterpret_cast<const ClassMetadata *>(cls);
  if (!type->isTypeMetadata() || nameable(type, 0)) return original(cls);
  // The class's own name stays in it: shims, tweaks and apps look for "HostingController" and the like.
  auto description = type->getDescription();
  char *name = nullptr;
  asprintf(&name, "%s_EncoreGeneric_%016lx", description ? description->Name.get() : "Class", (unsigned long)(uintptr_t)type);
  return name;      // kept by the Objective-C runtime for good
}

// Swift installed its own when libswiftCore was loaded, before this library.
__attribute__((constructor)) void install() { objc_setHook_lazyClassNamer(nameOf, &original); }

}
