package reddy_engine.test

import reddy_engine.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testWrongType(): Unit {
    @Expect(classifyServerError("WRONGTYPE Operation against a key holding the wrong kind of value"), "wrong_type")
}

@Test
func testAuthErrors(): Unit {
    @Expect(classifyServerError("NOAUTH Authentication required."), "auth_failed")
    @Expect(classifyServerError("WRONGPASS invalid username-password pair"), "auth_failed")
    @Expect(classifyServerError("ERR Client sent AUTH, but no password is set"), "auth_failed")
    @Expect(classifyServerError("ERR invalid password"), "auth_failed")
}

@Test
func testReadOnlyReplica(): Unit {
    @Expect(classifyServerError("READONLY You can't write against a read only replica."), "read_only")
}

@Test
func testInvalidDb(): Unit {
    @Expect(classifyServerError("ERR DB index is out of range"), "invalid_argument")
}

@Test
func testUnknownReplyFallsBackToServerError(): Unit {
    @Expect(classifyServerError("ERR unknown command 'BOGUS'"), "server_error")
    @Expect(classifyServerError(""), "server_error")
}
