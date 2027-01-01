package reddy_engine.test

import reddy_engine.format.*
import std.unittest.*
import std.unittest.testmacro.*

func hasSeg(line: RichLine, text: String, role: String): Bool {
    for (seg in line.segments) {
        if (seg.text == text && seg.role == role) {
            return true
        }
    }
    return false
}

func hasRole(line: RichLine, role: String): Bool {
    for (seg in line.segments) {
        if (seg.role == role) {
            return true
        }
    }
    return false
}

func joinedText(lines: Array<RichLine>): String {
    var out = ""
    for (line in lines) {
        out = out + line.text() + "\n"
    }
    return out
}

@Test
func testXmlRichLinesRoles(): Unit {
    let xml = "<?xml version=\"1.0\"?>\n<!-- note -->\n<catalog id=\"bk-1\">\n  <title>Hello</title>\n  <desc><![CDATA[raw <tag>]]></desc>\n</catalog>"
    let lines = xmlRichLines(xml, 100)
    @Expect(lines.size, 6)
    @Expect(hasSeg(lines[0], "xml", R_KEY), true)
    @Expect(hasSeg(lines[0], "\"1.0\"", R_STRING), true)
    @Expect(hasSeg(lines[1], "<!-- note -->", R_COMMENT), true)
    @Expect(hasSeg(lines[2], "catalog", R_KEY), true)
    @Expect(hasSeg(lines[2], "id", R_NUMBER), true)
    @Expect(hasSeg(lines[2], "\"bk-1\"", R_STRING), true)
    @Expect(hasSeg(lines[3], "title", R_KEY), true)
    @Expect(hasSeg(lines[3], "Hello", R_TEXT), true)
    @Expect(hasSeg(lines[4], "raw <tag>", R_STRING), true)
    // 跨行注释：首行到行尾都是注释，次行续上直到 -->
    let multi = xmlRichLines("<!-- line one\nline two -->\n<a/>", 100)
    @Expect(hasSeg(multi[0], "<!-- line one", R_COMMENT), true)
    @Expect(hasSeg(multi[1], "line two -->", R_COMMENT), true)
    @Expect(hasSeg(multi[2], "a", R_KEY), true)
}

@Test
func testJwtRichLinesSyntaxHighlight(): Unit {
    let token = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ1c2VyLTEwMDEiLCJyb2xlcyI6WyJhZG1pbiIsImVkaXRvciJdLCJpYXQiOjE3ODgwMDAwMDB9.sig-abc"
    let jwt = inspectJwt(token)
    @Expect(jwt.valid, true)
    let lines = jwtRichLines(token, jwt, 200)
    let text = joinedText(lines)
    @Expect(text.contains("Header"), true)
    @Expect(text.contains("Payload"), true)
    @Expect(text.contains("Signature"), true)
    @Expect(text.contains("user-1001"), true)
    @Expect(text.contains("1788000000"), true)
    var headerKey = false
    var payloadString = false
    var payloadNumber = false
    var signature = false
    for (line in lines) {
        if (hasSeg(line, "\"alg\"", R_KEY)) {
            headerKey = true
        }
        if (hasSeg(line, "\"user-1001\"", R_STRING)) {
            payloadString = true
        }
        if (hasSeg(line, "1788000000", R_NUMBER)) {
            payloadNumber = true
        }
        if (hasSeg(line, "sig-abc", R_NUMBER)) {
            signature = true
        }
    }
    @Expect(headerKey, true)
    @Expect(payloadString, true)
    @Expect(payloadNumber, true)
    @Expect(signature, true)
}
