package ohos_app_cangjie_entry.ffi

import reddy_engine.i18n.{tr, tf}

/*
 * 系统剪贴板封装：仓颉 SDK 26.0 未提供 ohos.pasteboard 绑定，
 * 这里直接桥接 native C API（libpasteboard + libudmf），
 * C 指针/unsafe 全部收敛在本文件，业务层只看到 copyPlainText 的安全字符串 API。
 */

foreign func OH_Pasteboard_Create(): CPointer<Unit>
foreign func OH_Pasteboard_Destroy(pasteboard: CPointer<Unit>): Unit
foreign func OH_Pasteboard_SetData(pasteboard: CPointer<Unit>, data: CPointer<Unit>): Int32

foreign func OH_UdmfData_Create(): CPointer<Unit>
foreign func OH_UdmfData_Destroy(pThis: CPointer<Unit>): Unit
foreign func OH_UdmfData_AddRecord(pThis: CPointer<Unit>, record: CPointer<Unit>): Int32

foreign func OH_UdmfRecord_Create(): CPointer<Unit>
foreign func OH_UdmfRecord_Destroy(pThis: CPointer<Unit>): Unit
foreign func OH_UdmfRecord_AddPlainText(pThis: CPointer<Unit>, plainText: CPointer<Unit>): Int32

foreign func OH_UdsPlainText_Create(): CPointer<Unit>
foreign func OH_UdsPlainText_Destroy(pThis: CPointer<Unit>): Unit
foreign func OH_UdsPlainText_SetContent(pThis: CPointer<Unit>, content: CString): Int32

/** 复制纯文本到系统剪贴板；返回空串表示成功，否则返回可读失败原因。 */
public func copyPlainText(text: String): String {
    if (text.size == 0) {
        return tr("ui.clipboard.empty")
    }
    let uds = unsafe { OH_UdsPlainText_Create() }
    if (uds.isNull()) {
        return tr("ui.clipboard.createFailed")
    }
    var record: ?CPointer<Unit> = None
    var data: ?CPointer<Unit> = None
    var pasteboard: ?CPointer<Unit> = None
    try {
        let ctext = unsafe { LibC.mallocCString(text) }
        try (res = ctext.asResource()) {
            let setTextCode = unsafe { OH_UdsPlainText_SetContent(uds, res.value) }
            if (setTextCode != 0) {
                return tf("ui.clipboard.textWriteFailed", [setTextCode.toString()])
            }
        }
        let rec = unsafe { OH_UdmfRecord_Create() }
        if (rec.isNull()) {
            return tr("ui.clipboard.recordCreateFailed")
        }
        record = Some(rec)
        let addTextCode = unsafe { OH_UdmfRecord_AddPlainText(rec, uds) }
        if (addTextCode != 0) {
            return tf("ui.clipboard.recordWriteFailed", [addTextCode.toString()])
        }
        let payload = unsafe { OH_UdmfData_Create() }
        if (payload.isNull()) {
            return tr("ui.clipboard.structCreateFailed")
        }
        data = Some(payload)
        let addRecordCode = unsafe { OH_UdmfData_AddRecord(payload, rec) }
        if (addRecordCode != 0) {
            return tf("ui.clipboard.recordAttachFailed", [addRecordCode.toString()])
        }
        let pb = unsafe { OH_Pasteboard_Create() }
        if (pb.isNull()) {
            return tr("ui.clipboard.serviceUnavailable")
        }
        pasteboard = Some(pb)
        let setDataCode = unsafe { OH_Pasteboard_SetData(pb, payload) }
        if (setDataCode != 0) {
            return tf("ui.clipboard.setDataFailed", [setDataCode.toString()])
        }
        return ""
    } finally {
        match (pasteboard) {
            case Some(p) => unsafe { OH_Pasteboard_Destroy(p) }
            case None => ()
        }
        match (data) {
            case Some(p) => unsafe { OH_UdmfData_Destroy(p) }
            case None => ()
        }
        match (record) {
            case Some(p) => unsafe { OH_UdmfRecord_Destroy(p) }
            case None => ()
        }
        unsafe { OH_UdsPlainText_Destroy(uds) }
    }
}
