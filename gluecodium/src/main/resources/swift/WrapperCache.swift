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

private final class WeakBox {
    weak var value: AnyObject?
    let identity: UnsafeMutableRawPointer

    init(_ value: AnyObject) {
        self.value = value
        self.identity = Unmanaged.passUnretained(value).toOpaque()
    }
}

final class WrapperCache {
    private static var cache: [_baseRef: WeakBox] = [:]
    // Creating or releasing a wrapper can re-enter the cache from its deinit.
    private static let lock = NSRecursiveLock()

    static func getOrCreate<T>(handle: _baseRef, create: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        if let value = cache[handle]?.value as? T {
            return value
        }
        let newValue = create()
        cache[handle] = WeakBox(newValue as AnyObject)
        return newValue
    }

    static func cache(handle: _baseRef, value: AnyObject) {
        lock.lock()
        defer { lock.unlock() }
        cache[handle] = WeakBox(value)
    }

    static func remove(handle: _baseRef, expected: UnsafeMutableRawPointer) {
        lock.lock()
        defer { lock.unlock() }
        if let box = cache[handle], box.identity == expected {
            cache.removeValue(forKey: handle)
        }
    }
}
