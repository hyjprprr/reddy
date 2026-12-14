package reddy_engine.test

import reddy_engine.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testWriteCommandsRejected(): Unit {
    @Expect(isWriteCommand("SET"), true)
    @Expect(isWriteCommand("DEL"), true)
    @Expect(isWriteCommand("ZREM"), true)
    @Expect(isWriteCommand("FLUSHALL"), true)
}

@Test
func testReadCommandsAllowed(): Unit {
    @Expect(isWriteCommand("GET"), false)
    @Expect(isWriteCommand("SCAN"), false)
    @Expect(isWriteCommand("HGETALL"), false)
    @Expect(isWriteCommand("SELECT"), false)
    @Expect(isWriteCommand("INFO"), false)
}

@Test
func testUnknownCommandAllowed(): Unit {
    @Expect(isWriteCommand("FT.SEARCH"), false)
}

@Test
func testListCursorAdvancesWhenPageFull(): Unit {
    @Expect(nextListCursor(0, 10, 10), "10")
    @Expect(nextListCursor(20, 5, 5), "25")
}

@Test
func testListCursorResetsWhenPageShort(): Unit {
    @Expect(nextListCursor(0, 10, 3), "0")
}

@Test
func testZsetPageHasMoreCountsPairs(): Unit {
    @Expect(zsetPageHasMore(10, 5), true)
    @Expect(zsetPageHasMore(8, 5), false)
}
