package ohos_app_cangjie_entry

import std.collection.ArrayList
import kit.UniversalKeystoreKit.*
import reddy_engine.format.{base64Decode, base64Encode}
import reddy_engine.text.{utf8Decode, utf8Encode}

/*
 * 凭据存储：密码只以 HUKS 密钥加密后的密文落盘。
 *
 * 别名规则与 ArkTS 版一致：`redis_easy.cred.<ref>`，其中 ref 是连接的稳定标识
 * （`p:host:port:db`，与 profiles.v1 里的 id 同源）。密文放在
 * `redis_easy_connections / cred.<ref>`，不进 profiles.v1，也不进导出文件。
 *
 * AES-256-GCM 不显式指定 NONCE 时，HUKS 返回 `密文 + AEAD(16) + NONCE(12)`；
 * 解密时再按同样长度切分并回填 NONCE 与 AE_TAG。AAD 固定为协议常量，
 * 保证同一连接的历史密文可解。
 */

let CRED_ALIAS_PREFIX: String = "redis_easy.cred."
let CRED_STORE_NAME: String = "redis_easy_connections"
let CRED_PREF_PREFIX: String = "cred."
let CRED_AAD_TEXT: String = "reddy.cred.v1"

let CRED_AEAD_LEN: Int64 = 16
let CRED_NONCE_LEN: Int64 = 12

func credentialRef(profile: ConnProfile): String {
    return "p:" + profile.host + ":" + profile.port.toString() + ":" + profile.db.toString()
}

func credentialAad(): Array<UInt8> {
    return utf8Encode(CRED_AAD_TEXT)
}

func credentialAlias(ref: String): String {
    return CRED_ALIAS_PREFIX + ref
}

func credentialPrefKey(ref: String): String {
    return CRED_PREF_PREFIX + ref
}

func copyBytes(source: Array<UInt8>, start: Int64, count: Int64): Array<UInt8> {
    let out = ArrayList<UInt8>()
    var i: Int64 = 0
    while (i < count) {
        out.add(source[start + i])
        i += 1
    }
    return out.toArray()
}

func credentialCipherProps(purpose: UInt32): ArrayList<HuksParam> {
    let props = ArrayList<HuksParam>()
    props.add(HuksParam(HuksTag.HUKS_TAG_ALGORITHM, HuksParamValue.Uint32Value(HuksKeyAlg.HUKS_ALG_AES)))
    props.add(HuksParam(HuksTag.HUKS_TAG_PURPOSE, HuksParamValue.Uint32Value(purpose)))
    props.add(HuksParam(HuksTag.HUKS_TAG_KEY_SIZE, HuksParamValue.Uint32Value(HuksKeySize.HUKS_AES_KEY_SIZE_256)))
    props.add(HuksParam(HuksTag.HUKS_TAG_PADDING, HuksParamValue.Uint32Value(HuksKeyPadding.HUKS_PADDING_NONE)))
    props.add(HuksParam(HuksTag.HUKS_TAG_BLOCK_MODE, HuksParamValue.Uint32Value(HuksCipherMode.HUKS_MODE_GCM)))
    return props
}

/** 确保该连接有可用的 HUKS 密钥；生成失败返回 false。 */
func ensureCredentialKey(ref: String): Bool {
    let alias = credentialAlias(ref)
    var exists = false
    try {
        exists = hasKeyItem(alias, HuksOptions())
    } catch (err: Exception) {
        exists = false
    }
    if (exists) {
        return true
    }
    try {
        let props = credentialCipherProps(HuksKeyPurpose.HUKS_KEY_PURPOSE_ENCRYPT | HuksKeyPurpose.HUKS_KEY_PURPOSE_DECRYPT)
        generateKeyItem(alias, HuksOptions(properties: props.toArray()))
        return true
    } catch (err: Exception) {
        return false
    }
}

/** 加密成功返回 base64 密文；失败返回空串（调用方按「未保存」处理）。 */
func encryptCredential(ref: String, plain: String): String {
    if (!ensureCredentialKey(ref)) {
        return ""
    }
    let props = credentialCipherProps(HuksKeyPurpose.HUKS_KEY_PURPOSE_ENCRYPT)
    props.add(HuksParam(HuksTag.HUKS_TAG_ASSOCIATED_DATA, HuksParamValue.BytesValue(credentialAad())))
    try {
        let handle = initSession(credentialAlias(ref), HuksOptions(properties: props.toArray()))
        let result = finishSession(handle.handle,
            HuksOptions(properties: props.toArray(), inData: utf8Encode(plain)))
        match (result) {
            case Some(bytes) => return base64Encode(bytes, true)
            case None => return ""
        }
    } catch (err: Exception) {
        return ""
    }
}

func decryptCredential(ref: String, encoded: String): String {
    let decoded = base64Decode(encoded)
    if (!decoded.ok) {
        return ""
    }
    let bytes = decoded.bytes
    if (bytes.size <= CRED_AEAD_LEN + CRED_NONCE_LEN) {
        return ""
    }
    let cipherLen = bytes.size - CRED_AEAD_LEN - CRED_NONCE_LEN
    let cipher = copyBytes(bytes, 0, cipherLen)
    let tag = copyBytes(bytes, cipherLen, CRED_AEAD_LEN)
    let nonce = copyBytes(bytes, cipherLen + CRED_AEAD_LEN, CRED_NONCE_LEN)
    let props = credentialCipherProps(HuksKeyPurpose.HUKS_KEY_PURPOSE_DECRYPT)
    props.add(HuksParam(HuksTag.HUKS_TAG_ASSOCIATED_DATA, HuksParamValue.BytesValue(credentialAad())))
    props.add(HuksParam(HuksTag.HUKS_TAG_NONCE, HuksParamValue.BytesValue(nonce)))
    props.add(HuksParam(HuksTag.HUKS_TAG_AE_TAG, HuksParamValue.BytesValue(tag)))
    try {
        let handle = initSession(credentialAlias(ref), HuksOptions(properties: props.toArray()))
        let result = finishSession(handle.handle,
            HuksOptions(properties: props.toArray(), inData: cipher))
        match (result) {
            case Some(bytes) => return utf8Decode(bytes)
            case None => return ""
        }
    } catch (err: Exception) {
        return ""
    }
}

/** 空密码等价于删除，避免留下「存在但为空」的凭据。 */
func saveCredential(ref: String, password: String): Unit {
    if (ref.size == 0) {
        return
    }
    if (password.size == 0) {
        removeCredential(ref)
        return
    }
    let cipherText = encryptCredential(ref, password)
    writePreference(CRED_STORE_NAME, credentialPrefKey(ref), cipherText)
}

func loadCredential(ref: String): String {
    if (ref.size == 0) {
        return ""
    }
    let cipherText = readPreference(CRED_STORE_NAME, credentialPrefKey(ref))
    if (cipherText.size == 0) {
        return ""
    }
    return decryptCredential(ref, cipherText)
}

/** 删除密文与 HUKS 密钥；不存在视为成功。 */
func removeCredential(ref: String): Unit {
    if (ref.size == 0) {
        return
    }
    writePreference(CRED_STORE_NAME, credentialPrefKey(ref), "")
    try {
        deleteKeyItem(credentialAlias(ref), HuksOptions())
    } catch (err: Exception) {
        ()
    }
}
