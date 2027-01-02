package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.tr
import reddy_engine.format.base64Decode
import reddy_engine.format.stripBase64Space

/*
 * 自定义 CA 的离线校验：只做「这段 PEM 是不是一张能解码的证书」与指纹展示，
 * 不依赖 stdx/OpenSSL，便于在宿主单测与 UI 输入时即时反馈。
 */

public class CertInspection {
    /** PEM 结构、Base64 与长度都通过时为 true。 */
    public var ok: Bool = false
    /** 识别到的证书张数（以 BEGIN/END 配对计）。 */
    public var certCount: Int64 = 0
    /** 第一张证书的 DER 字节数。 */
    public var derBytes: Int64 = 0
    /** 第一张证书的 SHA-256 指纹（大写十六进制，无分隔）。 */
    public var sha256: String = ""
    /** 失败原因，可直接展示给用户。 */
    public var error: String = ""
}

public let PEM_CERT_BEGIN: String = "-----BEGIN CERTIFICATE-----"
public let PEM_CERT_END: String = "-----END CERTIFICATE-----"

let SHA256_K: Array<Int64> = [
    0x428A2F98, 0x71374491, 0xB5C0FBCF, 0xE9B5DBA5, 0x3956C25B, 0x59F111F1, 0x923F82A4, 0xAB1C5ED5,
    0xD807AA98, 0x12835B01, 0x243185BE, 0x550C7DC3, 0x72BE5D74, 0x80DEB1FE, 0x9BDC06A7, 0xC19BF174,
    0xE49B69C1, 0xEFBE4786, 0x0FC19DC6, 0x240CA1CC, 0x2DE92C6F, 0x4A7484AA, 0x5CB0A9DC, 0x76F988DA,
    0x983E5152, 0xA831C66D, 0xB00327C8, 0xBF597FC7, 0xC6E00BF3, 0xD5A79147, 0x06CA6351, 0x14292967,
    0x27B70A85, 0x2E1B2138, 0x4D2C6DFC, 0x53380D13, 0x650A7354, 0x766A0ABB, 0x81C2C92E, 0x92722C85,
    0xA2BFE8A1, 0xA81A664B, 0xC24B8B70, 0xC76C51A3, 0xD192E819, 0xD6990624, 0xF40E3585, 0x106AA070,
    0x19A4C116, 0x1E376C08, 0x2748774C, 0x34B0BCB5, 0x391C0CB3, 0x4ED8AA4A, 0x5B9CCA4F, 0x682E6FF3,
    0x748F82EE, 0x78A5636F, 0x84C87814, 0x8CC70208, 0x90BEFFFA, 0xA4506CEB, 0xBEF9A3F7, 0xC67178F2
]

func shaRotr(value: Int64, bits: Int64): Int64 {
    return ((value >> bits) | (value << (32 - bits))) & 0xFFFFFFFF
}

func shaCh(x: Int64, y: Int64, z: Int64): Int64 {
    return (x & y) ^ ((x ^ 0xFFFFFFFF) & z)
}

func shaMaj(x: Int64, y: Int64, z: Int64): Int64 {
    return (x & y) ^ (x & z) ^ (y & z)
}

func shaSmallSigma0(x: Int64): Int64 {
    return shaRotr(x, 7) ^ shaRotr(x, 18) ^ (x >> 3)
}

func shaSmallSigma1(x: Int64): Int64 {
    return shaRotr(x, 17) ^ shaRotr(x, 19) ^ (x >> 10)
}

func shaBigSigma0(x: Int64): Int64 {
    return shaRotr(x, 2) ^ shaRotr(x, 13) ^ shaRotr(x, 22)
}

func shaBigSigma1(x: Int64): Int64 {
    return shaRotr(x, 6) ^ shaRotr(x, 11) ^ shaRotr(x, 25)
}

/** 纯仓颉 SHA-256：入参字节，返回 32 字节摘要。 */
public func sha256Bytes(input: Array<UInt8>): Array<UInt8> {
    let message = ArrayList<Int64>()
    for (b in input) {
        message.add(Int64(b))
    }
    let bitLength = Int64(input.size) * 8
    message.add(0x80)
    while (message.size % 64 != 56) {
        message.add(0)
    }
    var shift: Int64 = 56
    while (shift >= 0) {
        message.add((bitLength >> shift) & 0xFF)
        shift -= 8
    }
    var h0: Int64 = 0x6A09E667
    var h1: Int64 = 0xBB67AE85
    var h2: Int64 = 0x3C6EF372
    var h3: Int64 = 0xA54FF53A
    var h4: Int64 = 0x510E527F
    var h5: Int64 = 0x9B05688C
    var h6: Int64 = 0x1F83D9AB
    var h7: Int64 = 0x5BE0CD19
    var offset: Int64 = 0
    let words = Array<Int64>(64, repeat: 0)
    while (offset < message.size) {
        var i: Int64 = 0
        while (i < 16) {
            let base = offset + i * 4
            words[i] = (message[base] << 24) | (message[base + 1] << 16) |
                (message[base + 2] << 8) | message[base + 3]
            i += 1
        }
        while (i < 64) {
            let s0 = shaSmallSigma0(words[i - 15])
            let s1 = shaSmallSigma1(words[i - 2])
            words[i] = (words[i - 16] + s0 + words[i - 7] + s1) & 0xFFFFFFFF
            i += 1
        }
        var a = h0
        var b = h1
        var c = h2
        var d = h3
        var e = h4
        var f = h5
        var g = h6
        var h = h7
        i = 0
        while (i < 64) {
            let t1 = (h + shaBigSigma1(e) + shaCh(e, f, g) + SHA256_K[i] + words[i]) & 0xFFFFFFFF
            let t2 = (shaBigSigma0(a) + shaMaj(a, b, c)) & 0xFFFFFFFF
            h = g
            g = f
            f = e
            e = (d + t1) & 0xFFFFFFFF
            d = c
            c = b
            b = a
            a = (t1 + t2) & 0xFFFFFFFF
            i += 1
        }
        h0 = (h0 + a) & 0xFFFFFFFF
        h1 = (h1 + b) & 0xFFFFFFFF
        h2 = (h2 + c) & 0xFFFFFFFF
        h3 = (h3 + d) & 0xFFFFFFFF
        h4 = (h4 + e) & 0xFFFFFFFF
        h5 = (h5 + f) & 0xFFFFFFFF
        h6 = (h6 + g) & 0xFFFFFFFF
        h7 = (h7 + h) & 0xFFFFFFFF
        offset += 64
    }
    let result = ArrayList<UInt8>()
    let finalWords = [h0, h1, h2, h3, h4, h5, h6, h7]
    for (word in finalWords) {
        result.add(UInt8((word >> 24) & 0xFF))
        result.add(UInt8((word >> 16) & 0xFF))
        result.add(UInt8((word >> 8) & 0xFF))
        result.add(UInt8(word & 0xFF))
    }
    return result.toArray()
}

/** 32 字节摘要 → 大写十六进制。 */
public func hexUpper(bytes: Array<UInt8>): String {
    let digits = "0123456789ABCDEF"
    let runes = digits.toRuneArray()
    let out = StringBuilder()
    for (b in bytes) {
        out.append(runes[Int64(b) >> 4])
        out.append(runes[Int64(b) & 0xF])
    }
    return out.toString()
}

/**
 * 校验自定义 CA 文本（支持单行/多行 PEM，单行会先按 64 列折行）。
 * 只认第一张证书的 DER 与指纹；后续证书仅计数。
 */
public func inspectCertificatePem(text: String): CertInspection {
    let result = CertInspection()
    let trimmed = text.trimAscii()
    if (trimmed.size == 0) {
        result.error = tr("err.cert.empty")
        return result
    }
    let normalized = normalizePem(trimmed)
    let blocks = normalized.split(PEM_CERT_BEGIN)
    result.certCount = blocks.size - 1
    if (result.certCount <= 0) {
        result.error = tr("err.cert.noBegin")
        return result
    }
    let afterBegin = blocks[1]
    let bodyParts = afterBegin.split(PEM_CERT_END)
    if (bodyParts.size < 2) {
        result.error = tr("err.cert.noEnd")
        return result
    }
    let body = stripBase64Space(bodyParts[0])
    if (body.size == 0) {
        result.error = tr("err.cert.bodyEmpty")
        return result
    }
    let decoded = base64Decode(body)
    if (!decoded.ok) {
        result.error = tr("err.cert.base64")
        return result
    }
    if (decoded.bytes.size < 32) {
        result.error = tr("err.cert.derLength")
        return result
    }
    result.derBytes = Int64(decoded.bytes.size)
    result.sha256 = hexUpper(sha256Bytes(decoded.bytes))
    result.ok = true
    return result
}
