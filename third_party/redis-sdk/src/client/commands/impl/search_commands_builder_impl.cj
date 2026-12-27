/**
 * Copyright 2026 Beijing Baolande Software Corporation
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *    http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 *
 * Runtime Library Exception to the Apache 2.0 License:
 *
 * As an exception, if you use this Software to compile your source code and
 * portions of this Software are embedded into the binary product as a result,
 * you may redistribute such product without providing attribution as would
 * otherwise be required by Sections 4(a), 4(b) and 4(d) of the License.
 */

package redis_sdk.client.commands.impl

public class SearchCommandsBuilderImpl <: SearchCommandsBuilder {
    public func ftList(): ParameterizedRedisCommand<HashSet<String>> {
        let commandArgs = CommandArgs()
        return ParameterizedRedisCommand<HashSet<String>>(
            CommandType.FT_LIST,
            commandArgs,
            ResponseBuilderFactory.setOfStringBuilder
        )
    }

    public func ftAggregate(index: String, query: String): ParameterizedRedisCommand<AggregateResult> {
        let commandArgs = CommandArgs().key(index).add(query)
        return ParameterizedRedisCommand<AggregateResult>(
            CommandType.FTAGGREGATE,
            commandArgs,
            AggregateResultBuilder()
        )
    }

    public func ftAggregate(
        index: String,
        query: String,
        params: AggregateParams
    ): ParameterizedRedisCommand<AggregateResult> {
        let commandArgs = CommandArgs().key(index).add(query)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<AggregateResult>(
            CommandType.FTAGGREGATE,
            commandArgs,
            AggregateResultBuilder()
        )
    }

    public func ftAliasAdd(alias: String, index: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(alias).key(index)
        return ParameterizedRedisCommand<String>(
            CommandType.FTALIASADD,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ftAliasDel(alias: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(alias)
        return ParameterizedRedisCommand<String>(
            CommandType.FTALIASDEL,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ftAliasUpdate(alias: String, index: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(alias).key(index)
        return ParameterizedRedisCommand<String>(
            CommandType.FTALIASUPDATE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ftAlter(index: String, fields: Array<SearchSchemaField>): ParameterizedRedisCommand<String> {
        return ftAlter(index, fields, false)
    }

    public func ftAlter(
        index: String,
        fields: Array<SearchSchemaField>,
        skipInitialScan: Bool
    ): ParameterizedRedisCommand<String> {
        checkSchemaFieldsNotEmpty(fields, "FT.ALTER")
        let commandArgs = CommandArgs().key(index)
        if (skipInitialScan) {
            commandArgs.add(CommandKeyword.SKIPINITIALSCAN)
        }
        commandArgs.add(CommandKeyword.SCHEMA).add(CommandKeyword.ADD)
        for (field in fields) {
            field.buildArgs(commandArgs)
        }
        return ParameterizedRedisCommand<String>(
            CommandType.FTALTER,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ftConfigGet(option: String): ParameterizedRedisCommand<HashMap<String, ?String>> {
        let commandArgs = CommandArgs().add(CommandKeyword.GET).add(option)
        return ParameterizedRedisCommand<HashMap<String, ?String>>(
            CommandType.FTCONFIG,
            commandArgs,
            SearchConfigGetResultBuilder()
        )
    }

    public func ftConfigSet(option: String, value: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.SET).add(option).add(value)
        return ParameterizedRedisCommand<String>(
            CommandType.FTCONFIG,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ftCreate(index: String, schema: Array<SearchSchemaField>): ParameterizedRedisCommand<String> {
        checkSchemaFieldsNotEmpty(schema, "FT.CREATE")
        let commandArgs = CommandArgs().key(index)
        commandArgs.add(CommandKeyword.SCHEMA)
        for (field in schema) {
            field.buildArgs(commandArgs)
        }
        return ParameterizedRedisCommand<String>(
            CommandType.FTCREATE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ftCreate(
        index: String,
        params: SearchCreateParams,
        schema: Array<SearchSchemaField>
    ): ParameterizedRedisCommand<String> {
        checkSchemaFieldsNotEmpty(schema, "FT.CREATE")
        let commandArgs = CommandArgs().key(index)
        params.buildArgs(commandArgs)
        commandArgs.add(CommandKeyword.SCHEMA)
        for (field in schema) {
            field.buildArgs(commandArgs)
        }
        return ParameterizedRedisCommand<String>(
            CommandType.FTCREATE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ftCursorDel(index: String, cursorId: Int64): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().add(CommandKeyword.DEL).key(index).add(cursorId)
        return ParameterizedRedisCommand<String>(
            CommandType.FTCURSOR,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ftCursorRead(index: String, cursorId: Int64): ParameterizedRedisCommand<AggregateResult> {
        let commandArgs = CommandArgs().add(CommandKeyword.READ).key(index).add(cursorId)
        return ParameterizedRedisCommand<AggregateResult>(
            CommandType.FTCURSOR,
            commandArgs,
            AggregateResultBuilder()
        )
    }

    public func ftCursorRead(
        index: String,
        cursorId: Int64,
        count: Int64
    ): ParameterizedRedisCommand<AggregateResult> {
        let commandArgs = CommandArgs().add(CommandKeyword.READ).key(index).add(cursorId)
            .add(CommandKeyword.COUNT).add(count)
        return ParameterizedRedisCommand<AggregateResult>(
            CommandType.FTCURSOR,
            commandArgs,
            AggregateResultBuilder()
        )
    }

    public func ftDictAdd(dict: String, terms: Array<String>): ParameterizedRedisCommand<Int64> {
        checkTermsNotEmpty(terms, "FT.DICTADD")
        let commandArgs = CommandArgs().add(dict)
        for (term in terms) {
            commandArgs.add(term)
        }
        return ParameterizedRedisCommand<Int64>(
            CommandType.FTDICTADD,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func ftDictDel(dict: String, terms: Array<String>): ParameterizedRedisCommand<Int64> {
        checkTermsNotEmpty(terms, "FT.DICTDEL")
        let commandArgs = CommandArgs().add(dict)
        for (term in terms) {
            commandArgs.add(term)
        }
        return ParameterizedRedisCommand<Int64>(
            CommandType.FTDICTDEL,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func ftDictDump(dict: String): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().add(dict)
        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.FTDICTDUMP,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func ftDropIndex(index: String): ParameterizedRedisCommand<String> {
        return ftDropIndex(index, false)
    }

    public func ftDropIndex(index: String, deleteDocs: Bool): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(index)
        if (deleteDocs) {
            commandArgs.add(CommandKeyword.DD)
        }
        return ParameterizedRedisCommand<String>(
            CommandType.FTDROPINDEX,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ftExplain(index: String, query: String): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(index).add(query)
        return ParameterizedRedisCommand<String>(
            CommandType.FTEXPLAIN,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ftExplain(index: String, query: String, dialect: Int64): ParameterizedRedisCommand<String> {
        let commandArgs = CommandArgs().key(index).add(query).add(CommandKeyword.DIALECT).add(dialect)
        return ParameterizedRedisCommand<String>(
            CommandType.FTEXPLAIN,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ftExplainCli(index: String, query: String): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(index).add(query)
        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.FTEXPLAINCLI,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func ftExplainCli(
        index: String,
        query: String,
        dialect: Int64
    ): ParameterizedRedisCommand<ArrayList<String>> {
        let commandArgs = CommandArgs().key(index).add(query).add(CommandKeyword.DIALECT).add(dialect)
        return ParameterizedRedisCommand<ArrayList<String>>(
            CommandType.FTEXPLAINCLI,
            commandArgs,
            ResponseBuilderFactory.listOfStringBuilder
        )
    }

    public func ftInfo(index: String): ParameterizedRedisCommand<HashMap<String, Any>> {
        let commandArgs = CommandArgs().key(index)
        return ParameterizedRedisCommand<HashMap<String, Any>>(
            CommandType.FTINFO,
            commandArgs,
            ResponseBuilderFactory.mapOfAnyBuilder
        )
    }

    public func ftProfile(
        index: String,
        queryType: SearchProfileType,
        query: String
    ): ParameterizedRedisCommand<SearchProfileResult> {
        return ftProfile(index, queryType, query, false)
    }

    public func ftProfile(
        index: String,
        queryType: SearchProfileType,
        query: String,
        limited: Bool
    ): ParameterizedRedisCommand<SearchProfileResult> {
        let commandArgs = CommandArgs().key(index).add(queryType)
        if (limited) {
            commandArgs.add(CommandKeyword.LIMITED)
        }
        commandArgs.add(CommandKeyword.QUERY).add(query)
        return ParameterizedRedisCommand<SearchProfileResult>(
            CommandType.FTPROFILE,
            commandArgs,
            SearchProfileResultBuilder()
        )
    }

    public func ftSearch(index: String, query: String): ParameterizedRedisCommand<SearchResult> {
        let commandArgs = CommandArgs().key(index).add(query)
        return ParameterizedRedisCommand<SearchResult>(
            CommandType.FTSEARCH,
            commandArgs,
            SearchResultBuilder(false, false, false)
        )
    }

    public func ftSearch(index: String, query: String, params: SearchParams): ParameterizedRedisCommand<SearchResult> {
        let commandArgs = CommandArgs().key(index).add(query)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<SearchResult>(
            CommandType.FTSEARCH,
            commandArgs,
            SearchResultBuilder(params.isWithScores(), params.isWithPayloads(), params.isNoContent())
        )
    }

    public func ftSpellCheck(index: String, query: String): ParameterizedRedisCommand<ArrayList<SpellCheckResult>> {
        let commandArgs = CommandArgs().key(index).add(query)
        return ParameterizedRedisCommand<ArrayList<SpellCheckResult>>(
            CommandType.FTSPELLCHECK,
            commandArgs,
            SpellCheckResultBuilder()
        )
    }

    public func ftSpellCheck(
        index: String,
        query: String,
        params: SpellCheckParams
    ): ParameterizedRedisCommand<ArrayList<SpellCheckResult>> {
        let commandArgs = CommandArgs().key(index).add(query)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<ArrayList<SpellCheckResult>>(
            CommandType.FTSPELLCHECK,
            commandArgs,
            SpellCheckResultBuilder()
        )
    }

    public func ftSynDump(index: String): ParameterizedRedisCommand<HashMap<String, ArrayList<String>>> {
        let commandArgs = CommandArgs().key(index)
        return ParameterizedRedisCommand<HashMap<String, ArrayList<String>>>(
            CommandType.FTSYNDUMP,
            commandArgs,
            SynDumpResultBuilder()
        )
    }

    public func ftSynUpdate(
        index: String,
        synonymGroupId: String,
        terms: Array<String>
    ): ParameterizedRedisCommand<String> {
        return ftSynUpdate(index, synonymGroupId, terms, false)
    }

    public func ftSynUpdate(
        index: String,
        synonymGroupId: String,
        terms: Array<String>,
        skipInitialScan: Bool
    ): ParameterizedRedisCommand<String> {
        checkTermsNotEmpty(terms, "FT.SYNUPDATE")
        let commandArgs = CommandArgs().key(index).add(synonymGroupId)
        if (skipInitialScan) {
            commandArgs.add(CommandKeyword.SKIPINITIALSCAN)
        }
        for (term in terms) {
            commandArgs.add(term)
        }
        return ParameterizedRedisCommand<String>(
            CommandType.FTSYNUPDATE,
            commandArgs,
            ResponseBuilderFactory.stringBuilder
        )
    }

    public func ftTagVals(index: String, fieldName: String): ParameterizedRedisCommand<HashSet<String>> {
        let commandArgs = CommandArgs().key(index).add(fieldName)
        return ParameterizedRedisCommand<HashSet<String>>(
            CommandType.FTTAGVALS,
            commandArgs,
            ResponseBuilderFactory.setOfStringBuilder
        )
    }

    private static func checkTermsNotEmpty(terms: Array<String>, commandName: String): Unit {
        if (terms.isEmpty()) {
            throw RedisException("The terms of ${commandName} must not be empty")
        }
    }

    private static func checkSchemaFieldsNotEmpty(fields: Array<SearchSchemaField>, commandName: String): Unit {
        if (fields.isEmpty()) {
            throw RedisException("The schema fields of ${commandName} must not be empty")
        }
    }
}

/**
 * 搜索命令响应解析的工具方法
 */
class SearchResponseHelper {
    /**
     * 将 RedisMessage 转换为可空的字符串
     */
    static func toNillableString(message: RedisMessage): ?String {
        if (let Some(bulkStringMessage) <- (message as BulkStringRedisMessage)) {
            return bulkStringMessage.getStringValue()
        } else if (let Some(stringMessage) <- (message as StringRedisMessage)) {
            return stringMessage.getValue()
        } else if (let Some(integerMessage) <- (message as IntegerRedisMessage)) {
            return integerMessage.getValue().toString()
        } else if (let Some(doubleMessage) <- (message as DoubleRedisMessage)) {
            return doubleMessage.getValue().toString()
        } else if (let Some(boolMessage) <- (message as BooleanRedisMessage)) {
            return boolMessage.getValue().toString()
        } else if (let Some(verbatimMessage) <- (message as VerbatimRedisMessage)) {
            return verbatimMessage.getStringContent()
        } else if (let Some(bigNumberMessage) <- (message as BigNumberRedisMessage)) {
            return bigNumberMessage.getValue()
        } else if (let Some(nullMessage) <- (message as NullRedisMessage)) {
            return None
        } else if (let Some(arraysMessage) <- (message as ArraysRedisMessage)) {
            if (arraysMessage.isNull()) {
                return None
            }
            let builder = StringBuilder()
            var first = true
            if (let Some(children) <- arraysMessage.getValue()) {
                for (child in children) {
                    if (let Some(part) <- toNillableString(child)) {
                        if (!first) {
                            builder.append(",")
                        }
                        builder.append(part)
                        first = false
                    }
                }
            }
            return builder.toString()
        } else if (let Some(errorMessage) <- (message as ErrorRedisMessage)) {
            throw RedisException(errorMessage.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }

    /**
     * 将 RedisMessage 转换为浮点数
     */
    static func toDouble(message: RedisMessage): ?Float64 {
        if (let Some(doubleMessage) <- (message as DoubleRedisMessage)) {
            return doubleMessage.getValue()
        } else if (let Some(integerMessage) <- (message as IntegerRedisMessage)) {
            return Float64(integerMessage.getValue())
        } else if (let Some(bulkStringMessage) <- (message as BulkStringRedisMessage)) {
            if (let Some(value) <- bulkStringMessage.getStringValue()) {
                return Float64.parse(value)
            }
            return None
        } else if (let Some(stringMessage) <- (message as StringRedisMessage)) {
            return Float64.parse(stringMessage.getValue())
        } else if (let Some(nullMessage) <- (message as NullRedisMessage)) {
            return None
        } else if (let Some(errorMessage) <- (message as ErrorRedisMessage)) {
            throw RedisException(errorMessage.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }

    /**
     * 解析键值对结构的字段（兼容 RESP2 的扁平数组与 RESP3 的 Map）
     */
    static func buildProperties(message: RedisMessage): HashMap<String, ?String> {
        let properties = HashMap<String, ?String>()
        if (let Some(mapMessage) <- (message as MapRedisMessage)) {
            for (keyValue in mapMessage.getValue()) {
                if (let Some(key) <- toNillableString(keyValue.getKey())) {
                    properties.add(key, toNillableString(keyValue.getValue()))
                }
            }
            return properties
        }

        if (let Some(arraysMessage) <- (message as ArraysRedisMessage)) {
            if (arraysMessage.isNull()) {
                return properties
            }
            if (let Some(children) <- arraysMessage.getValue()) {
                var index = 0
                while (index + 1 < children.size) {
                    if (let Some(key) <- toNillableString(children[index])) {
                        properties.add(key, toNillableString(children[index + 1]))
                    }
                    index = index + 2
                }
            }
            return properties
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }

    /**
     * 从 MapRedisMessage 中查找指定名称的值
     */
    static func findMapValue(mapMessage: MapRedisMessage, keyName: String): ?RedisMessage {
        for (keyValue in mapMessage.getValue()) {
            if (let Some(key) <- toNillableString(keyValue.getKey())) {
                if (key == keyName) {
                    return keyValue.getValue()
                }
            }
        }
        return None
    }
}

/**
 * 解析 FT.SEARCH 命令的响应
 *
 * RESP2: [total, docId, [score], [payload], [fields...], ...]
 * RESP3: {"total_results": N, "results": [{"id": ..., "score": ..., "extra_attributes": {...}}, ...], ...}
 */
public class SearchResultBuilder <: ResponseBuilder<SearchResult> {
    private let withScores: Bool
    private let withPayloads: Bool
    private let noContent: Bool

    public init(withScores: Bool, withPayloads: Bool, noContent: Bool) {
        this.withScores = withScores
        this.withPayloads = withPayloads
        this.noContent = noContent
    }

    public func build(message: RedisMessage): SearchResult {
        if (let Some(mapMessage) <- (message as MapRedisMessage)) {
            return buildFromResp3Map(mapMessage)
        } else if (let Some(arraysMessage) <- (message as ArraysRedisMessage)) {
            return buildFromResp2Array(arraysMessage)
        } else if (let Some(errorMessage) <- (message as ErrorRedisMessage)) {
            throw RedisException(errorMessage.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }

    private func buildFromResp3Map(mapMessage: MapRedisMessage): SearchResult {
        let searchResult = SearchResult()
        if (let Some(totalMessage) <- SearchResponseHelper.findMapValue(mapMessage, "total_results")) {
            searchResult.totalResults = ResponseBuilderFactory.integerBuilder.build(totalMessage)
        }

        if (let Some(resultsMessage) <- SearchResponseHelper.findMapValue(mapMessage, "results")) {
            if (let Some(resultsArray) <- (resultsMessage as ArraysRedisMessage)) {
                if (let Some(children) <- resultsArray.getValue()) {
                    for (child in children) {
                        searchResult.documents.add(buildResp3Document(child))
                    }
                }
            }
        }

        return searchResult
    }

    private func buildResp3Document(message: RedisMessage): SearchDocument {
        let document = SearchDocument()
        if (let Some(mapMessage) <- (message as MapRedisMessage)) {
            for (keyValue in mapMessage.getValue()) {
                if (let Some(key) <- SearchResponseHelper.toNillableString(keyValue.getKey())) {
                    let valueMessage = keyValue.getValue()
                    match (key) {
                        case "id" => document.id = SearchResponseHelper.toNillableString(valueMessage).getOrThrow()
                        case "score" => document.score = SearchResponseHelper.toDouble(valueMessage)
                        case "payload" => document.payload = SearchResponseHelper.toNillableString(valueMessage)
                        case "extra_attributes" => document.properties = SearchResponseHelper.buildProperties(
                            valueMessage)
                        case "values" =>
                            // values 与 extra_attributes 可能同时出现，values 为空时不覆盖已解析的属性
                            if (document.properties.isEmpty()) {
                                document.properties = SearchResponseHelper.buildProperties(valueMessage)
                            }
                        case _ => { => }
                    }
                }
            }
            return document
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }

    private func buildFromResp2Array(arraysMessage: ArraysRedisMessage): SearchResult {
        let searchResult = SearchResult()
        if (let Some(children) <- arraysMessage.getValue()) {
            if (children.size == 0) {
                return searchResult
            }

            searchResult.totalResults = ResponseBuilderFactory.integerBuilder.build(children[0])
            var index = 1
            while (index < children.size) {
                let document = SearchDocument()
                document.id = SearchResponseHelper.toNillableString(children[index]).getOrThrow()
                index++

                if (withScores) {
                    document.score = SearchResponseHelper.toDouble(children[index])
                    index++
                }

                if (withPayloads) {
                    document.payload = SearchResponseHelper.toNillableString(children[index])
                    index++
                }

                if (!noContent) {
                    document.properties = SearchResponseHelper.buildProperties(children[index])
                    index++
                }

                searchResult.documents.add(document)
            }
        }

        return searchResult
    }
}

/**
 * 解析 FT.AGGREGATE / FT.CURSOR READ 命令的响应
 *
 * RESP2 普通聚合: [total, row1, row2, ...]，游标: [[total, row1, ...], cursorId]
 * RESP3 普通聚合: {"total_results": N, "results": [...]}，游标: {"results": [...], "cursor": id}
 */
public class AggregateResultBuilder <: ResponseBuilder<AggregateResult> {
    public func build(message: RedisMessage): AggregateResult {
        if (let Some(mapMessage) <- (message as MapRedisMessage)) {
            return buildFromResp3Map(mapMessage)
        } else if (let Some(arraysMessage) <- (message as ArraysRedisMessage)) {
            return buildFromResp2Array(arraysMessage)
        } else if (let Some(errorMessage) <- (message as ErrorRedisMessage)) {
            throw RedisException(errorMessage.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }

    private func buildFromResp3Map(mapMessage: MapRedisMessage): AggregateResult {
        let result = AggregateResult()
        if (let Some(totalMessage) <- SearchResponseHelper.findMapValue(mapMessage, "total_results")) {
            result.totalResults = ResponseBuilderFactory.integerBuilder.build(totalMessage)
        }

        if (let Some(cursorMessage) <- SearchResponseHelper.findMapValue(mapMessage, "cursor")) {
            result.cursorId = ResponseBuilderFactory.integerBuilder.build(cursorMessage)
        }

        if (let Some(resultsMessage) <- SearchResponseHelper.findMapValue(mapMessage, "results")) {
            buildRows(resultsMessage, result)
        }

        return result
    }

    private func buildFromResp2Array(arraysMessage: ArraysRedisMessage): AggregateResult {
        if (let Some(children) <- arraysMessage.getValue()) {
            // 游标格式: [[total, row1, ...], cursorId]（RESP2）或 [结果Map, cursorId]（RESP3）
            if (children.size == 2 && (children[1] as IntegerRedisMessage).isSome()) {
                if (let Some(resultsArray) <- (children[0] as ArraysRedisMessage)) {
                    let result = AggregateResult()
                    result.cursorId = ResponseBuilderFactory.integerBuilder.build(children[1])
                    buildFromResp2Results(resultsArray, result)
                    return result
                }

                if (let Some(resultsMap) <- (children[0] as MapRedisMessage)) {
                    let result = buildFromResp3Map(resultsMap)
                    result.cursorId = ResponseBuilderFactory.integerBuilder.build(children[1])
                    return result
                }
            }

            // 普通格式: [total, row1, ...]
            let result = AggregateResult()
            buildFromResp2Results(arraysMessage, result)
            return result
        }

        return AggregateResult()
    }

    private func buildFromResp2Results(arraysMessage: ArraysRedisMessage, result: AggregateResult): Unit {
        if (let Some(children) <- arraysMessage.getValue()) {
            if (children.size == 0) {
                return
            }

            result.totalResults = ResponseBuilderFactory.integerBuilder.build(children[0])
            var index = 1
            while (index < children.size) {
                result.rows.add(SearchResponseHelper.buildProperties(children[index]))
                index++
            }
        }
    }

    private func buildRows(resultsMessage: RedisMessage, result: AggregateResult): Unit {
        if (let Some(resultsArray) <- (resultsMessage as ArraysRedisMessage)) {
            if (resultsArray.isNull()) {
                return
            }
            if (let Some(children) <- resultsArray.getValue()) {
                for (child in children) {
                    result.rows.add(buildRow(child))
                }
            }
        }
    }

    private func buildRow(message: RedisMessage): HashMap<String, ?String> {
        // RESP3 中聚合的每行是 {extra_attributes: {...}, values: [...]} 结构，字段实际在 extra_attributes 中
        if (let Some(mapMessage) <- (message as MapRedisMessage)) {
            if (let Some(extraAttributes) <- SearchResponseHelper.findMapValue(mapMessage, "extra_attributes")) {
                return SearchResponseHelper.buildProperties(extraAttributes)
            }
            return SearchResponseHelper.buildProperties(message)
        }

        return SearchResponseHelper.buildProperties(message)
    }
}

/**
 * 解析 FT.PROFILE 命令的响应
 *
 * RESP2: [查询结果, 性能分析信息]，性能分析信息为 [[key, value], ...] 形式的数组
 * RESP3: {"Results": 查询结果, "Profile": 性能分析信息}
 */
public class SearchProfileResultBuilder <: ResponseBuilder<SearchProfileResult> {
    public func build(message: RedisMessage): SearchProfileResult {
        if (let Some(mapMessage) <- (message as MapRedisMessage)) {
            // RESP3: 搜索结果与 profile 合并在同一个 Map 中，profile 键为小写
            let result = SearchProfileResult()
            if (let Some(resultsMessage) <- SearchResponseHelper.findMapValue(mapMessage, "results")) {
                result.results = ListOfNillableAnyResponseBuilder.buildToNillableAny(resultsMessage)
            } else if (let Some(resultsMessage) <- SearchResponseHelper.findMapValue(mapMessage, "Results")) {
                result.results = ListOfNillableAnyResponseBuilder.buildToNillableAny(resultsMessage)
            }

            if (let Some(profileMessage) <- SearchResponseHelper.findMapValue(mapMessage, "profile")) {
                result.profile = buildProfileInfo(profileMessage)
            } else if (let Some(profileMessage) <- SearchResponseHelper.findMapValue(mapMessage, "Profile")) {
                result.profile = buildProfileInfo(profileMessage)
            }
            return result
        } else if (let Some(arraysMessage) <- (message as ArraysRedisMessage)) {
            if (let Some(children) <- arraysMessage.getValue()) {
                if (children.size != 2) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expect 2 but ${children.size}")
                }

                let result = SearchProfileResult()
                result.results = ListOfNillableAnyResponseBuilder.buildToNillableAny(children[0])
                result.profile = buildProfileInfo(children[1])
                return result
            }

            throw RedisException("Incompatible type, null arrays is not the expect type")
        } else if (let Some(errorMessage) <- (message as ErrorRedisMessage)) {
            throw RedisException(errorMessage.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }

    private func buildProfileInfo(message: RedisMessage): HashMap<String, Any> {
        let results = HashMap<String, Any>()
        if (let Some(mapMessage) <- (message as MapRedisMessage)) {
            for (keyValue in mapMessage.getValue()) {
                if (let Some(key) <- SearchResponseHelper.toNillableString(keyValue.getKey())) {
                    if (let Some(value) <- ListOfNillableAnyResponseBuilder.buildToNillableAny(keyValue.getValue())) {
                        results.add(key, value)
                    }
                }
            }
            return results
        }

        if (let Some(arraysMessage) <- (message as ArraysRedisMessage)) {
            if (arraysMessage.isNull()) {
                return results
            }
            if (let Some(children) <- arraysMessage.getValue()) {
                for (child in children) {
                    // 每个子元素是 [key, value] 形式的数组
                    if (let Some(pairMessage) <- (child as ArraysRedisMessage)) {
                        if (let Some(pairChildren) <- pairMessage.getValue()) {
                            if (pairChildren.size >= 2) {
                                if (let Some(key) <- SearchResponseHelper.toNillableString(pairChildren[0])) {
                                    if (let Some(value) <- ListOfNillableAnyResponseBuilder.buildToNillableAny(
                                        pairChildren[1])) {
                                        results.add(key, value)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            return results
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}

/**
 * 解析 FT.SPELLCHECK 命令的响应
 *
 * RESP2: [["TERM", term, [[score, suggestion], ...]], ...]
 * RESP3: {"results": {term: [[score, suggestion], ...], ...}}
 */
public class SpellCheckResultBuilder <: ResponseBuilder<ArrayList<SpellCheckResult>> {
    public func build(message: RedisMessage): ArrayList<SpellCheckResult> {
        if (let Some(mapMessage) <- (message as MapRedisMessage)) {
            let results = ArrayList<SpellCheckResult>()
            if (let Some(resultsMessage) <- SearchResponseHelper.findMapValue(mapMessage, "results")) {
                if (let Some(innerMap) <- (resultsMessage as MapRedisMessage)) {
                    for (keyValue in innerMap.getValue()) {
                        let spellCheckResult = SpellCheckResult()
                        spellCheckResult.term = SearchResponseHelper.toNillableString(keyValue.getKey()).getOrThrow()
                        buildSuggestions(keyValue.getValue(), spellCheckResult)
                        results.add(spellCheckResult)
                    }
                }
            }
            return results
        } else if (let Some(arraysMessage) <- (message as ArraysRedisMessage)) {
            let results = ArrayList<SpellCheckResult>()
            if (arraysMessage.isNull()) {
                return results
            }
            if (let Some(children) <- arraysMessage.getValue()) {
                for (child in children) {
                    if (let Some(termMessage) <- (child as ArraysRedisMessage)) {
                        if (let Some(termChildren) <- termMessage.getValue()) {
                            // ["TERM", term, suggestions]
                            if (termChildren.size >= 3) {
                                let spellCheckResult = SpellCheckResult()
                                spellCheckResult.term = SearchResponseHelper.toNillableString(termChildren[1])
                                    .getOrThrow()
                                buildSuggestions(termChildren[2], spellCheckResult)
                                results.add(spellCheckResult)
                            }
                        }
                    }
                }
            }
            return results
        } else if (let Some(errorMessage) <- (message as ErrorRedisMessage)) {
            throw RedisException(errorMessage.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }

    private func buildSuggestions(message: RedisMessage, spellCheckResult: SpellCheckResult): Unit {
        if (let Some(arraysMessage) <- (message as ArraysRedisMessage)) {
            if (arraysMessage.isNull()) {
                return
            }
            if (let Some(children) <- arraysMessage.getValue()) {
                for (child in children) {
                    // RESP3 中每个建议是 {suggestion: score} 的 Map
                    if (let Some(suggestionMap) <- (child as MapRedisMessage)) {
                        for (keyValue in suggestionMap.getValue()) {
                            if (let Some(suggestion) <- SearchResponseHelper.toNillableString(keyValue.getKey())) {
                                if (let Some(score) <- SearchResponseHelper.toDouble(keyValue.getValue())) {
                                    spellCheckResult.suggestions.add((score, suggestion))
                                }
                            }
                        }
                        continue
                    }

                    // RESP2 中每个建议是 [score, suggestion] 的数组
                    if (let Some(suggestionMessage) <- (child as ArraysRedisMessage)) {
                        if (let Some(suggestionChildren) <- suggestionMessage.getValue()) {
                            if (suggestionChildren.size >= 2) {
                                let score = SearchResponseHelper.toDouble(suggestionChildren[0]).getOrThrow()
                                let suggestion = SearchResponseHelper.toNillableString(suggestionChildren[1])
                                    .getOrThrow()
                                spellCheckResult.suggestions.add((score, suggestion))
                            }
                        }
                    }
                }
            }
        }
    }
}

/**
 * 解析 FT.SYNDUMP 命令的响应
 *
 * RESP2: [term, [groupId, ...], term, [groupId, ...], ...]
 * RESP3: {term: [groupId, ...], ...}
 */
public class SynDumpResultBuilder <: ResponseBuilder<HashMap<String, ArrayList<String>>> {
    public func build(message: RedisMessage): HashMap<String, ArrayList<String>> {
        let results = HashMap<String, ArrayList<String>>()
        if (let Some(mapMessage) <- (message as MapRedisMessage)) {
            for (keyValue in mapMessage.getValue()) {
                if (let Some(key) <- SearchResponseHelper.toNillableString(keyValue.getKey())) {
                    results.add(key, buildGroupIds(keyValue.getValue()))
                }
            }
            return results
        } else if (let Some(arraysMessage) <- (message as ArraysRedisMessage)) {
            if (arraysMessage.isNull()) {
                return results
            }
            if (let Some(children) <- arraysMessage.getValue()) {
                var index = 0
                while (index + 1 < children.size) {
                    if (let Some(key) <- SearchResponseHelper.toNillableString(children[index])) {
                        results.add(key, buildGroupIds(children[index + 1]))
                    }
                    index = index + 2
                }
            }
            return results
        } else if (let Some(errorMessage) <- (message as ErrorRedisMessage)) {
            throw RedisException(errorMessage.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }

    private func buildGroupIds(message: RedisMessage): ArrayList<String> {
        let groupIds = ArrayList<String>()
        if (let Some(arraysMessage) <- (message as ArraysRedisMessage)) {
            if (arraysMessage.isNull()) {
                return groupIds
            }
            if (let Some(children) <- arraysMessage.getValue()) {
                for (child in children) {
                    if (let Some(groupId) <- SearchResponseHelper.toNillableString(child)) {
                        groupIds.add(groupId)
                    }
                }
            }
        }
        return groupIds
    }
}

/**
 * 解析 FT.CONFIG GET 命令的响应
 *
 * RESP2: [[option, value], ...]
 * RESP3: {option: value, ...}
 */
public class SearchConfigGetResultBuilder <: ResponseBuilder<HashMap<String, ?String>> {
    public func build(message: RedisMessage): HashMap<String, ?String> {
        let results = HashMap<String, ?String>()
        if (let Some(mapMessage) <- (message as MapRedisMessage)) {
            for (keyValue in mapMessage.getValue()) {
                if (let Some(key) <- SearchResponseHelper.toNillableString(keyValue.getKey())) {
                    results.add(key, SearchResponseHelper.toNillableString(keyValue.getValue()))
                }
            }
            return results
        } else if (let Some(arraysMessage) <- (message as ArraysRedisMessage)) {
            if (arraysMessage.isNull()) {
                return results
            }
            if (let Some(children) <- arraysMessage.getValue()) {
                for (child in children) {
                    if (let Some(pairMessage) <- (child as ArraysRedisMessage)) {
                        if (let Some(pairChildren) <- pairMessage.getValue()) {
                            if (pairChildren.size >= 2) {
                                if (let Some(key) <- SearchResponseHelper.toNillableString(pairChildren[0])) {
                                    results.add(key, SearchResponseHelper.toNillableString(pairChildren[1]))
                                }
                            }
                        }
                    }
                }
            }
            return results
        } else if (let Some(errorMessage) <- (message as ErrorRedisMessage)) {
            throw RedisException(errorMessage.getValue())
        }

        throw RedisException("Incompatible type, ${message.getType()} is not the expect type")
    }
}
