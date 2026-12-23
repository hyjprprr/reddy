package reddy_engine.test

import reddy_engine.*
import reddy_engine.format.*
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testSha256KnownVectors(): Unit {
    @Expect(hexUpper(sha256Bytes(Array<UInt8>())),
        "E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855")
    @Expect(hexUpper(sha256Bytes(textBytes("abc"))),
        "BA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD")
    let long = "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"
    @Expect(hexUpper(sha256Bytes(textBytes(long))),
        "248D6A61D20638B8E5C026930C3E6039A33CE45964FF2167F6ECEDD419DB06C1")
}

@Test
func testInspectCertificatePem(): Unit {
    let empty = inspectCertificatePem("   ")
    @Expect(empty.ok, false)
    @Expect(inspectCertificatePem("not a pem").ok, false)

    var der = ArrayList<UInt8>()
    var i: Int64 = 0
    while (i < 48) {
        der.add(UInt8(i))
        i += 1
    }
    let body = base64Encode(der.toArray(), true)
    let single = PEM_CERT_BEGIN + "\n" + body + "\n" + PEM_CERT_END
    let info = inspectCertificatePem(single)
    @Expect(info.ok, true)
    @Expect(info.certCount, 1)
    @Expect(info.derBytes, 48)
    @Expect(info.sha256.size, 64)
    // 单行 PEM（无换行）应被 normalizePem 折行后同样识别
    let oneLine = PEM_CERT_BEGIN + body + PEM_CERT_END
    @Expect(inspectCertificatePem(oneLine).ok, true)

    let two = single + "\n" + single
    @Expect(inspectCertificatePem(two).certCount, 2)
}
