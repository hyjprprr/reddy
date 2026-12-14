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

import redis_sdk.client.api.CommandExecutor

public class SearchCommandsImpl <: BaseCommand & SearchCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func ftList(): HashSet<String> {
        let command = RedisCommandBuilder.ftList()
        return executeCommand<HashSet<String>>(command)
    }

    public func ftAggregate(index: String, query: String): AggregateResult {
        let command = RedisCommandBuilder.ftAggregate(index, query)
        return executeCommand<AggregateResult>(command)
    }

    public func ftAggregate(index: String, query: String, params: AggregateParams): AggregateResult {
        let command = RedisCommandBuilder.ftAggregate(index, query, params)
        return executeCommand<AggregateResult>(command)
    }

    public func ftAliasAdd(alias: String, index: String): String {
        let command = RedisCommandBuilder.ftAliasAdd(alias, index)
        return executeCommand<String>(command)
    }

    public func ftAliasDel(alias: String): String {
        let command = RedisCommandBuilder.ftAliasDel(alias)
        return executeCommand<String>(command)
    }

    public func ftAliasUpdate(alias: String, index: String): String {
        let command = RedisCommandBuilder.ftAliasUpdate(alias, index)
        return executeCommand<String>(command)
    }

    public func ftAlter(index: String, fields: Array<SearchSchemaField>): String {
        let command = RedisCommandBuilder.ftAlter(index, fields)
        return executeCommand<String>(command)
    }

    public func ftAlter(index: String, fields: Array<SearchSchemaField>, skipInitialScan: Bool): String {
        let command = RedisCommandBuilder.ftAlter(index, fields, skipInitialScan)
        return executeCommand<String>(command)
    }

    public func ftConfigGet(option: String): HashMap<String, ?String> {
        let command = RedisCommandBuilder.ftConfigGet(option)
        return executeCommand<HashMap<String, ?String>>(command)
    }

    public func ftConfigSet(option: String, value: String): String {
        let command = RedisCommandBuilder.ftConfigSet(option, value)
        return executeCommand<String>(command)
    }

    public func ftCreate(index: String, schema: Array<SearchSchemaField>): String {
        let command = RedisCommandBuilder.ftCreate(index, schema)
        return executeCommand<String>(command)
    }

    public func ftCreate(index: String, params: SearchCreateParams, schema: Array<SearchSchemaField>): String {
        let command = RedisCommandBuilder.ftCreate(index, params, schema)
        return executeCommand<String>(command)
    }

    public func ftCursorDel(index: String, cursorId: Int64): String {
        let command = RedisCommandBuilder.ftCursorDel(index, cursorId)
        return executeCommand<String>(command)
    }

    public func ftCursorRead(index: String, cursorId: Int64): AggregateResult {
        let command = RedisCommandBuilder.ftCursorRead(index, cursorId)
        return executeCommand<AggregateResult>(command)
    }

    public func ftCursorRead(index: String, cursorId: Int64, count: Int64): AggregateResult {
        let command = RedisCommandBuilder.ftCursorRead(index, cursorId, count)
        return executeCommand<AggregateResult>(command)
    }

    public func ftDictAdd(dict: String, terms: Array<String>): Int64 {
        let command = RedisCommandBuilder.ftDictAdd(dict, terms)
        return executeCommand<Int64>(command)
    }

    public func ftDictDel(dict: String, terms: Array<String>): Int64 {
        let command = RedisCommandBuilder.ftDictDel(dict, terms)
        return executeCommand<Int64>(command)
    }

    public func ftDictDump(dict: String): ArrayList<String> {
        let command = RedisCommandBuilder.ftDictDump(dict)
        return executeCommand<ArrayList<String>>(command)
    }

    public func ftDropIndex(index: String): String {
        let command = RedisCommandBuilder.ftDropIndex(index)
        return executeCommand<String>(command)
    }

    public func ftDropIndex(index: String, deleteDocs: Bool): String {
        let command = RedisCommandBuilder.ftDropIndex(index, deleteDocs)
        return executeCommand<String>(command)
    }

    public func ftExplain(index: String, query: String): String {
        let command = RedisCommandBuilder.ftExplain(index, query)
        return executeCommand<String>(command)
    }

    public func ftExplain(index: String, query: String, dialect: Int64): String {
        let command = RedisCommandBuilder.ftExplain(index, query, dialect)
        return executeCommand<String>(command)
    }

    public func ftExplainCli(index: String, query: String): ArrayList<String> {
        let command = RedisCommandBuilder.ftExplainCli(index, query)
        return executeCommand<ArrayList<String>>(command)
    }

    public func ftExplainCli(index: String, query: String, dialect: Int64): ArrayList<String> {
        let command = RedisCommandBuilder.ftExplainCli(index, query, dialect)
        return executeCommand<ArrayList<String>>(command)
    }

    public func ftInfo(index: String): HashMap<String, Any> {
        let command = RedisCommandBuilder.ftInfo(index)
        return executeCommand<HashMap<String, Any>>(command)
    }

    public func ftProfile(index: String, queryType: SearchProfileType, query: String): SearchProfileResult {
        let command = RedisCommandBuilder.ftProfile(index, queryType, query)
        return executeCommand<SearchProfileResult>(command)
    }

    public func ftProfile(
        index: String,
        queryType: SearchProfileType,
        query: String,
        limited: Bool
    ): SearchProfileResult {
        let command = RedisCommandBuilder.ftProfile(index, queryType, query, limited)
        return executeCommand<SearchProfileResult>(command)
    }

    public func ftSearch(index: String, query: String): SearchResult {
        let command = RedisCommandBuilder.ftSearch(index, query)
        return executeCommand<SearchResult>(command)
    }

    public func ftSearch(index: String, query: String, params: SearchParams): SearchResult {
        let command = RedisCommandBuilder.ftSearch(index, query, params)
        return executeCommand<SearchResult>(command)
    }

    public func ftSpellCheck(index: String, query: String): ArrayList<SpellCheckResult> {
        let command = RedisCommandBuilder.ftSpellCheck(index, query)
        return executeCommand<ArrayList<SpellCheckResult>>(command)
    }

    public func ftSpellCheck(index: String, query: String, params: SpellCheckParams): ArrayList<SpellCheckResult> {
        let command = RedisCommandBuilder.ftSpellCheck(index, query, params)
        return executeCommand<ArrayList<SpellCheckResult>>(command)
    }

    public func ftSynDump(index: String): HashMap<String, ArrayList<String>> {
        let command = RedisCommandBuilder.ftSynDump(index)
        return executeCommand<HashMap<String, ArrayList<String>>>(command)
    }

    public func ftSynUpdate(index: String, synonymGroupId: String, terms: Array<String>): String {
        let command = RedisCommandBuilder.ftSynUpdate(index, synonymGroupId, terms)
        return executeCommand<String>(command)
    }

    public func ftSynUpdate(index: String, synonymGroupId: String, terms: Array<String>, skipInitialScan: Bool): String {
        let command = RedisCommandBuilder.ftSynUpdate(index, synonymGroupId, terms, skipInitialScan)
        return executeCommand<String>(command)
    }

    public func ftTagVals(index: String, fieldName: String): HashSet<String> {
        let command = RedisCommandBuilder.ftTagVals(index, fieldName)
        return executeCommand<HashSet<String>>(command)
    }
}
