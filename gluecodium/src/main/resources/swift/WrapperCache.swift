// -------------------------------------------------------------------------------------------------
// Copyright (C) 2016-2026 HERE Europe B.V.
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
//
// SPDX-License-Identifier: Apache-2.0
// License-Filename: LICENSE
//
// -------------------------------------------------------------------------------------------------

import Foundation

// WeakBox holds both a weak reference (for normal use) and an unowned identity reference
final class WeakBox<T: AnyObject> {
    weak var value: T?
    let identity: UnsafeMutableRawPointer

    init(_ value: T) {
        self.value = value
        self.identity = Unmanaged.passUnretained(value).toOpaque()
    }
}

// Thread-safe, identity-aware cache for Swift wrapper objects
final class WrapperCache {
    private static var cache: [Int64: WeakBox<AnyObject>] = [:]
    private static let lock = DispatchQueue(label: "com.gluecodium.wrapperCache")

    /// Retrieves a cached object if available, otherwise creates and stores it
    static func getOrCreate<T>(handle: Int64, create: () -> T) -> T {
        return lock.sync {
            if let box = cache[handle], let value = box.value as? T {
                return value
            }
            let newValue = create()
            cache[handle] = WeakBox(newValue as AnyObject)
            return newValue
        }
    }

    /// Removes the cached object only if it's still the expected one (by identity)
    static func remove(handle: Int64, expected: UnsafeMutableRawPointer) {
        lock.sync {
            if let box = cache[handle], box.identity == expected {
                cache.removeValue(forKey: handle)
            }
        }
    }
}
