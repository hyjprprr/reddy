package reddy_engine.test

import reddy_engine.ports.*
import std.collection.HashMap
import std.unittest.*
import std.unittest.testmacro.*

class MemoryPreferences <: PreferencesPort {
    private let values = HashMap<String, String>()

    public func getString(name: String, key: String, defValue: String): String {
        let composed = name + "/" + key
        return if (values.contains(composed)) {
            values[composed]
        } else {
            defValue
        }
    }

    public func putString(name: String, key: String, value: String): Unit {
        values[name + "/" + key] = value
    }

    public func flush(_: String): Unit {
        ()
    }
}

@Test
func testPreferencesPortStubKeepsValues(): Unit {
    let port: PreferencesPort = MemoryPreferences()
    @Expect(port.getString("app", "theme", "system"), "system")
    port.putString("app", "theme", "dark")
    @Expect(port.getString("app", "theme", "system"), "dark")
    port.flush("app")
}
