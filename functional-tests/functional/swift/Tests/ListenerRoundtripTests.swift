// -------------------------------------------------------------------------------------------------
// Copyright (C) 2016-2019 HERE Europe B.V.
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

import XCTest
import functional

class ListenerRoundtripTests: XCTestCase {

    private class WrapperThread: Thread {
        let complex: NestedInterfaceOne
        let startGate: DispatchSemaphore
        let completed: XCTestExpectation
        private(set) var invalidValue = false

        init(instance: NestedInterfaceOne, startGate: DispatchSemaphore, completed: XCTestExpectation) {
            self.complex = instance
            self.startGate = startGate
            self.completed = completed
        }

        override func main() {
            defer { completed.fulfill() }
            startGate.wait()
            for _ in 0..<10000 {
                do {
                    let instance = complex.getInterfaceOne()
                    if instance.getStringValue() != "Hello" {
                        invalidValue = true
                    }
                }
            }
        }
    }

    private class SimpleInterfaceImpl: SimpleInterfaceOne {
        var value = "Swift"

        func setStringValue(stringValue: String) {
            value = stringValue
        }

        func getStringValue() -> String {
            return value
        }
    }

    private func getComplexObject() -> NestedInterfaceOne {
        let simpleOne = InterfacesFactory.createSimpleInterfaceOne()
        simpleOne.setStringValue(stringValue: "Hello")
        let simpleTwo = InterfacesFactory.createSimpleInterfaceOne()
        simpleTwo.setStringValue(stringValue: "World")
        let complex = InterfacesFactory.createNestedInterfaceOne()
        complex.setSameTypeInterfaces(interfaceOne: simpleOne, interfaceTwo: simpleTwo)
        return complex
    }

    var providerImplWasCalled = false
    var route: Route?
    var routeImpl: RouteImpl?

    class RouteImpl: Route {
    }

    class RouteProviderImpl: RouteProvider {

        var parent: ListenerRoundtripTests

        init(_ parent: ListenerRoundtripTests) {
            self.parent = parent
        }

        public func setRoute(route: Route) {
            parent.providerImplWasCalled = true
            parent.route = route
            parent.routeImpl = route as? RouteImpl
        }
    }

    func testListenerRoundTripPreservesType() {
        Nlp.setRoute(routeProvider: RouteProviderImpl(self), route: RouteImpl())

        XCTAssertTrue(providerImplWasCalled)
        XCTAssertNotNil(route)
        XCTAssertNotNil(routeImpl)
    }

    func testOriginalSwiftObjectIsReturnedBack() {
        let route = RouteImpl()
        RouteStorage.route = route
        XCTAssertTrue(RouteStorage.route === route)
    }

    func testChildClassRoundTrip() {
        let listener = SomeIndicator()

        XCTAssertTrue(RealBase.compareListenerToInitial(listener))
    }

    func testConvolutedRoundTrip() {
        let listener = SomeIndicator()
        let base = RealBase()

        base.addLifecycleListener(listener)

        XCTAssertTrue(listener.isWeakPtrAlive())
    }

    func testWrappedObjectForDataRaceOnDestruction() {
        let complex = getComplexObject()
        let startGate = DispatchSemaphore(value: 0)
        let completed1 = expectation(description: "First wrapper thread completed")
        let completed2 = expectation(description: "Second wrapper thread completed")
        let thread1 = WrapperThread(instance: complex, startGate: startGate, completed: completed1)
        let thread2 = WrapperThread(instance: complex, startGate: startGate, completed: completed2)
        thread1.start()
        thread2.start()
        startGate.signal()
        startGate.signal()

        wait(for: [completed1, completed2], timeout: 30)

        XCTAssertFalse(thread1.invalidValue)
        XCTAssertFalse(thread2.invalidValue)
    }

    func testNativeInterfaceWrapperIdentity() {
        let simple = InterfacesFactory.createSimpleInterfaceOne()
        let complex = InterfacesFactory.createNestedInterfaceOne()
        complex.setSameTypeInterfaces(interfaceOne: simple, interfaceTwo: simple)

        XCTAssertTrue(complex.getInterfaceOne() === simple)
        XCTAssertTrue(complex.getInterfaceTwo() === simple)
    }

    func testNativeWrapperIsNotRetainedByCache() {
        let complex = getComplexObject()
        weak var wrapper: AnyObject?
        do {
            let instance = complex.getInterfaceOne()
            wrapper = instance
            XCTAssertTrue(instance === complex.getInterfaceOne())
        }

        XCTAssertNil(wrapper)
        XCTAssertEqual(complex.getInterfaceOne().getStringValue(), "Hello")
    }

    func testOriginalSwiftInterfaceIsReturnedBack() {
        let simple = SimpleInterfaceImpl()
        let complex = InterfacesFactory.createNestedInterfaceOne()
        complex.setSameTypeInterfaces(interfaceOne: simple, interfaceTwo: simple)

        XCTAssertTrue(complex.getInterfaceOne() === simple)
        XCTAssertTrue(complex.getInterfaceTwo() === simple)
    }

    static var allTests = [
        ("testListenerRoundTripPreservesType", testListenerRoundTripPreservesType),
        ("testOriginalSwiftObjectIsReturnedBack", testOriginalSwiftObjectIsReturnedBack),
        ("testChildClassRoundTrip", testChildClassRoundTrip),
        ("testConvolutedRoundTrip", testConvolutedRoundTrip),
        ("testWrappedObjectForDataRaceOnDestruction", testWrappedObjectForDataRaceOnDestruction),
        ("testNativeInterfaceWrapperIdentity", testNativeInterfaceWrapperIdentity),
        ("testNativeWrapperIsNotRetainedByCache", testNativeWrapperIsNotRetainedByCache),
        ("testOriginalSwiftInterfaceIsReturnedBack", testOriginalSwiftInterfaceIsReturnedBack)
    ]
}
