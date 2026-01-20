# SwiftData Array Serialization

**Date:** 2026-01-20

## Problem

SwiftData/CoreData cannot natively store `[String]` arrays. When using plain `[String]` properties in `@Model` classes, you get runtime errors:

```
CoreData: Could not materialize Objective-C class named "Array" from declared attribute value type "Array<String>" of attribute named toAddresses
```

## Approaches Tried

### 1. Plain `[String]` (Failed)
```swift
var toAddresses: [String]
```
Results in the "Could not materialize" error above.

### 2. `.transformable` attribute (Failed)
```swift
@Attribute(.transformable(by: NSValueTransformerName.secureUnarchiveFromDataTransformerName.rawValue))
var toAddresses: [String]
```
Still produces warnings:
```
CoreData: One or more models in this application are using transformable properties with transformer names that are either unset, or set to NSKeyedUnarchiveFromDataTransformerName...
```

This warning persists even with the secure transformer and a fresh database.

### 3. Manual JSON Serialization (Works)
```swift
private var toAddressesData: Data?

var toAddresses: [String] {
    get { (try? JSONDecoder().decode([String].self, from: toAddressesData ?? Data())) ?? [] }
    set { toAddressesData = try? JSONEncoder().encode(newValue) }
}
```

## Solution

Use manual JSON serialization with:
- Private `Data?` stored property for persistence
- Computed property for public `[String]` access
- JSONEncoder/JSONDecoder for serialization

### Important: Initializer Pattern

In the initializer, assign directly to the backing `Data` property, not the computed property. Using computed properties in `init` causes "'self' used before all stored properties are initialized" errors.

```swift
init(toAddresses: [String] = []) {
    // Correct: assign to backing property
    self.toAddressesData = try? JSONEncoder().encode(toAddresses)

    // Wrong: can't use computed property before stored props initialized
    // self.toAddresses = toAddresses
}
```

## Affected Properties in Email.swift

- `toAddresses: [String]` → `toAddressesData: Data?`
- `ccAddresses: [String]` → `ccAddressesData: Data?`
- `bccAddresses: [String]` → `bccAddressesData: Data?`
- `labelIds: [String]` → `labelIdsData: Data?`

## Why Manual Over Transformable

1. No CoreData warnings
2. Uses modern Codable/JSON instead of NSCoding/NSKeyedArchiver
3. Full control over serialization format
4. Easier to debug (can inspect stored JSON)
5. More predictable behavior
