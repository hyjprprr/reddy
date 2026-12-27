package reddy_engine.test

import reddy_engine.*
import reddy_engine.core.*
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

class ScriptedBatch <: BatchExecutor {
    public let sent = ArrayList<Array<Array<String>>>()
    public var replies: Array<RespValue> = Array<RespValue>()

    public func executeBatch(commands: Array<Array<String>>): Array<RespValue> {
        this.sent.add(commands)
        return this.replies
    }
}

func planText(commands: Array<Array<String>>): String {
    var out = ""
    var i: Int64 = 0
    while (i < commands.size) {
        if (i > 0) {
            out += " | "
        }
        out += hCmd(commands[i])
        i += 1
    }
    return out
}

@Test
func testRowIndexAndSorting(): Unit {
    @Expect(rowIndex("3"), 3)
    @Expect(rowIndex("103"), 103)
    @Expect(rowIndex("field:3"), -1)
    @Expect(rowIndex("-1"), -1)
    let rows: Array<ValueRow> = [
        ValueRow("f2", ["f2", "b"], true),
        ValueRow("f1", ["f1", "a"], true)
    ]
    let byField = sortValueRows(rows, "field", false)
    @Expect(byField[0].id, "f1")
    @Expect(rows[0].id, "f2")
    let byValueDesc = sortValueRows(rows, "value", true)
    @Expect(byValueDesc[0].id, "f2")
    let lrows: Array<ValueRow> = [
        ValueRow("103", ["103", "x"], true),
        ValueRow("101", ["101", "a"], true)
    ]
    @Expect(sortValueRows(lrows, "index", false)[0].id, "101")
}

@Test
func testApplyWriteToView(): Unit {
    let view = ValueView.empty(T_HASH)
    view.columns.add("字段")
    view.columns.add("值")
    view.rows.add(ValueRow("f2", ["f2", "b"], true))
    view.rows.add(ValueRow("f1", ["f1", "a"], true))
    view.total = 2
    let updated = applyWriteToView(view, W_UPDATE, "f2", "z", -1, "f2")
    @Expect(updated.rows[0].cells[1], "z")
    @Expect(view.rows[0].cells[1], "b")
    let added = applyWriteToView(view, W_ADD, "f3", "c", -1, "")
    @Expect(added.rows.size, 3)
    @Expect(added.total, 3)
    let removed = applyWriteToView(view, W_REMOVE, "", "", -1, "f1")
    @Expect(removed.rows.size, 1)
    @Expect(removed.total, 1)

    let listView = ValueView.empty(T_LIST)
    listView.columns.add("#")
    listView.columns.add("值")
    listView.rows.add(ValueRow("103", ["103", "x"], true))
    listView.total = 500
    listView.hasMore = true
    let listUpdated = applyWriteToView(listView, W_UPDATE, "", "y", 103, "103")
    @Expect(listUpdated.rows[0].cells[1], "y")
    let listAdded = applyWriteToView(listView, W_ADD, "", "new", -1, "")
    @Expect(listAdded.rows[1].id, "500")
    let listRemoved = applyWriteToView(listView, W_REMOVE, "", "x", 103, "103")
    @Expect(listRemoved.rows.size, 0)
    @Expect(listRemoved.total, 499)
}

@Test
func testActionMatrix(): Unit {
    @Expect(canCopyWhole(T_STRING), true)
    @Expect(canEditWhole(T_STRING), true)
    @Expect(canCopyWhole(T_JSON), true)
    @Expect(canEditWhole(T_JSON), true)
    @Expect(canCopyWhole(T_HASH), false)
    @Expect(canEditWhole(T_HASH), false)
    @Expect(canAdd(T_HASH), true)
    @Expect(addLabel(T_HASH), "字段")
    @Expect(addLabel(T_LIST), "元素")
    @Expect(addLabel(T_SET), "成员")
    @Expect(canEditRow(T_SET, ValueRow("m", ["m"], true)), true)
    @Expect(addLabel(T_STREAM), "消息")
    @Expect(canAdd(T_ZSET), true)
    @Expect(addLabel(T_ZSET), "成员")
    @Expect(canEditRow(T_ZSET, ValueRow("m", ["1", "m", "2.5"], true)), true)
    @Expect(canRemoveRow(T_ZSET, ValueRow("m", ["1", "m", "2.5"], true)), true)
    @Expect(canEditRow(T_GEO, ValueRow("m", ["m", "1", "2"], true)), true)
    @Expect(canAdd(T_GEO), true)
    @Expect(canRemoveRow(T_GEO, ValueRow("m", ["m", "1", "2"], true)), true)
    @Expect(!canCopyWhole(T_BITMAP), true)
    @Expect(actionsForType(T_BITMAP).rowEdit, true)
    @Expect(actionsForType(T_BITMAP).rowRemove, true)
    @Expect(actionsForType(T_BITMAP).add, true)
    @Expect(!canCopyWhole(T_HLL), true)
    @Expect(actionsForType(T_HLL).rowEdit, false)
    @Expect(actionsForType(T_HLL).rowRemove, false)
    @Expect(actionsForType(T_HLL).add, true)
    @Expect(rowRemoveValue(T_STREAM, ValueRow("id-1", ["id-1", "f=v"], true)), "id-1")
    @Expect(rowRemoveValue(T_ZSET, ValueRow("m", ["1", "m", "2.5"], true)), "m")
    @Expect(rowRemoveValue(T_LIST, ValueRow("3", ["3", "v"], true)), "v")
    @Expect(rowEditValue(T_ZSET, ValueRow("m", ["1", "m", "2.5"], true)), "2.5")
    @Expect(canEditRow(T_HASH, ValueRow("f", ["f", "v"], false)), false)
    @Expect(canRemoveRow(T_SET, ValueRow("m", ["m"], false)), false)
    @Expect(isScoreEdit(T_ZSET, W_UPDATE), true)
    @Expect(isScoreEdit(T_HASH, W_ADD), false)
    @Expect(canInspectCell(T_ZSET, 1, "a"), true)
    @Expect(canInspectCell(T_ZSET, 2, "2.5"), false)
}

@Test
func testValueReaderPlansAndOverride(): Unit {
    let batch = ScriptedBatch()
    batch.replies = [hI(3), hB("abc")]
    let meta = KeyMeta()
    meta.key = "k"
    meta.rawType = T_STRING
    meta.encoding = "embstr"
    let reader = ValueReader(batch, true)
    let view = reader.read(meta, PageRequest.first(100), "")
    @Expect(planText(batch.sent[0]), "STRLEN k | GETRANGE k 0 99")
    @Expect(view.typeId, T_STRING)
    @Expect(view.text, "abc")
    @Expect(view.total, 3)

    let forcedBatch = ScriptedBatch()
    forcedBatch.replies = [hI(1), hI(8), hB("x")]
    let forced = ValueReader(forcedBatch, true).read(meta, PageRequest.first(100), T_BITMAP)
    @Expect(forced.typeId, T_BITMAP)
    @Expect(planText(forcedBatch.sent[0]).contains("BITCOUNT"), true)
}

@Test
func testValueReaderUsesMetaHllAndRejectsBadOverride(): Unit {
    let hllBatch = ScriptedBatch()
    hllBatch.replies = [hI(42), hI(12)]
    let hllMeta = KeyMeta()
    hllMeta.key = "h"
    hllMeta.rawType = T_STRING
    hllMeta.encoding = "raw"
    hllMeta.typeId = T_HLL
    let hllView = ValueReader(hllBatch, true).read(hllMeta, PageRequest.first(10), "")
    @Expect(planText(hllBatch.sent[0]), "PFCOUNT h | STRLEN h")
    @Expect(hllView.text, "42")
    @Expect(hllView.typeId, T_HLL)

    let hashBatch = ScriptedBatch()
    hashBatch.replies = [hI(2), hB("f"), hB("v")]
    let hashMeta = KeyMeta()
    hashMeta.key = "hkey"
    hashMeta.rawType = T_HASH
    hashMeta.typeId = T_HASH
    hashMeta.encoding = "hashtable"
    let bad = ValueReader(hashBatch, true).read(hashMeta, PageRequest.first(10), T_STRING)
    let sent = planText(hashBatch.sent[0])
    @Expect(sent.contains("GETRANGE"), false)
    @Expect(sent.contains("HSCAN"), true)
    @Expect(bad.typeId, T_HASH)
}
