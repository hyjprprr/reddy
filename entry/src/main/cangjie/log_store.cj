package ohos_app_cangjie_entry

import std.collection.ArrayList
import kit.AbilityKit.UIAbilityContext
import ohos.file.fs.{FileIo, OpenMode}
import reddy_engine.{LogEntry, parseLogLine, serializeLogEntry}

let LOG_FILE_NAME: String = "/reddy-log.jsonl"

func logFilePath(ctx: UIAbilityContext): String {
    return ctx.filesDir + LOG_FILE_NAME
}

func loadDiskLog(): ArrayList<LogEntry> {
    let out = ArrayList<LogEntry>()
    match (appContext) {
        case Some(ctx) =>
            let path = logFilePath(ctx)
            if (FileIo.access(path)) {
                let raw = FileIo.readText(path)
                for (line in raw.split("\n")) {
                    match (parseLogLine(line)) {
                        case Some(entry) => out.add(entry)
                        case None => ()
                    }
                }
            }
        case None => ()
    }
    return out
}

func rewriteDiskLog(entries: Array<LogEntry>): Unit {
    match (appContext) {
        case Some(ctx) =>
            let path = logFilePath(ctx)
            let builder = StringBuilder()
            for (entry in entries) {
                builder.append(serializeLogEntry(entry))
                builder.append("\n")
            }
            let file = FileIo.open(path, mode: OpenMode.CREATE | OpenMode.READ_WRITE | OpenMode.TRUNC)
            FileIo.write(file.fd, builder.toString())
            FileIo.close(file)
        case None => ()
    }
}

func clearDiskLog(): Unit {
    match (appContext) {
        case Some(ctx) =>
            let path = logFilePath(ctx)
            if (FileIo.access(path)) {
                let file = FileIo.open(path, mode: OpenMode.CREATE | OpenMode.READ_WRITE | OpenMode.TRUNC)
                FileIo.close(file)
            }
        case None => ()
    }
}

func diskLogKb(): String {
    match (appContext) {
        case Some(ctx) =>
            let path = logFilePath(ctx)
            if (!FileIo.access(path)) {
                return "0.0"
            }
            let file = FileIo.open(path, mode: OpenMode.READ_ONLY)
            let stat = FileIo.stat(file.fd)
            FileIo.close(file)
            return formatLogKb(stat.size)
        case None => return "0.0"
    }
}

func formatLogKb(bytes: Int64): String {
    if (bytes <= 0) {
        return "0.0"
    }
    let tenths = (bytes * 10) / 1024
    return (tenths / 10).toString() + "." + (tenths % 10).toString()
}
