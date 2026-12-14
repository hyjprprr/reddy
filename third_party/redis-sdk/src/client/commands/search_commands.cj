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

package redis_sdk.client.commands

public interface SearchCommands {
    func ftList(): HashSet<String>

    func ftAggregate(index: String, query: String): AggregateResult

    func ftAggregate(index: String, query: String, params: AggregateParams): AggregateResult

    func ftAliasAdd(alias: String, index: String): String

    func ftAliasDel(alias: String): String

    func ftAliasUpdate(alias: String, index: String): String

    func ftAlter(index: String, fields: Array<SearchSchemaField>): String

    func ftAlter(index: String, fields: Array<SearchSchemaField>, skipInitialScan: Bool): String

    func ftConfigGet(option: String): HashMap<String, ?String>

    func ftConfigSet(option: String, value: String): String

    func ftCreate(index: String, schema: Array<SearchSchemaField>): String

    func ftCreate(index: String, params: SearchCreateParams, schema: Array<SearchSchemaField>): String

    func ftCursorDel(index: String, cursorId: Int64): String

    func ftCursorRead(index: String, cursorId: Int64): AggregateResult

    func ftCursorRead(index: String, cursorId: Int64, count: Int64): AggregateResult

    func ftDictAdd(dict: String, terms: Array<String>): Int64

    func ftDictDel(dict: String, terms: Array<String>): Int64

    func ftDictDump(dict: String): ArrayList<String>

    func ftDropIndex(index: String): String

    func ftDropIndex(index: String, deleteDocs: Bool): String

    func ftExplain(index: String, query: String): String

    func ftExplain(index: String, query: String, dialect: Int64): String

    func ftExplainCli(index: String, query: String): ArrayList<String>

    func ftExplainCli(index: String, query: String, dialect: Int64): ArrayList<String>

    func ftInfo(index: String): HashMap<String, Any>

    func ftProfile(index: String, queryType: SearchProfileType, query: String): SearchProfileResult

    func ftProfile(index: String, queryType: SearchProfileType, query: String, limited: Bool): SearchProfileResult

    func ftSearch(index: String, query: String): SearchResult

    func ftSearch(index: String, query: String, params: SearchParams): SearchResult

    func ftSpellCheck(index: String, query: String): ArrayList<SpellCheckResult>

    func ftSpellCheck(index: String, query: String, params: SpellCheckParams): ArrayList<SpellCheckResult>

    func ftSynDump(index: String): HashMap<String, ArrayList<String>>

    func ftSynUpdate(index: String, synonymGroupId: String, terms: Array<String>): String

    func ftSynUpdate(index: String, synonymGroupId: String, terms: Array<String>, skipInitialScan: Bool): String

    func ftTagVals(index: String, fieldName: String): HashSet<String>
}

public interface SearchCommandsBuilder {
    func ftList(): ParameterizedRedisCommand<HashSet<String>>

    func ftAggregate(index: String, query: String): ParameterizedRedisCommand<AggregateResult>

    func ftAggregate(index: String, query: String, params: AggregateParams): ParameterizedRedisCommand<AggregateResult>

    func ftAliasAdd(alias: String, index: String): ParameterizedRedisCommand<String>

    func ftAliasDel(alias: String): ParameterizedRedisCommand<String>

    func ftAliasUpdate(alias: String, index: String): ParameterizedRedisCommand<String>

    func ftAlter(index: String, fields: Array<SearchSchemaField>): ParameterizedRedisCommand<String>

    func ftAlter(index: String, fields: Array<SearchSchemaField>, skipInitialScan: Bool): ParameterizedRedisCommand<String>

    func ftConfigGet(option: String): ParameterizedRedisCommand<HashMap<String, ?String>>

    func ftConfigSet(option: String, value: String): ParameterizedRedisCommand<String>

    func ftCreate(index: String, schema: Array<SearchSchemaField>): ParameterizedRedisCommand<String>

    func ftCreate(index: String, params: SearchCreateParams, schema: Array<SearchSchemaField>): ParameterizedRedisCommand<String>

    func ftCursorDel(index: String, cursorId: Int64): ParameterizedRedisCommand<String>

    func ftCursorRead(index: String, cursorId: Int64): ParameterizedRedisCommand<AggregateResult>

    func ftCursorRead(index: String, cursorId: Int64, count: Int64): ParameterizedRedisCommand<AggregateResult>

    func ftDictAdd(dict: String, terms: Array<String>): ParameterizedRedisCommand<Int64>

    func ftDictDel(dict: String, terms: Array<String>): ParameterizedRedisCommand<Int64>

    func ftDictDump(dict: String): ParameterizedRedisCommand<ArrayList<String>>

    func ftDropIndex(index: String): ParameterizedRedisCommand<String>

    func ftDropIndex(index: String, deleteDocs: Bool): ParameterizedRedisCommand<String>

    func ftExplain(index: String, query: String): ParameterizedRedisCommand<String>

    func ftExplain(index: String, query: String, dialect: Int64): ParameterizedRedisCommand<String>

    func ftExplainCli(index: String, query: String): ParameterizedRedisCommand<ArrayList<String>>

    func ftExplainCli(index: String, query: String, dialect: Int64): ParameterizedRedisCommand<ArrayList<String>>

    func ftInfo(index: String): ParameterizedRedisCommand<HashMap<String, Any>>

    func ftProfile(index: String, queryType: SearchProfileType, query: String): ParameterizedRedisCommand<SearchProfileResult>

    func ftProfile(
        index: String,
        queryType: SearchProfileType,
        query: String,
        limited: Bool
    ): ParameterizedRedisCommand<SearchProfileResult>

    func ftSearch(index: String, query: String): ParameterizedRedisCommand<SearchResult>

    func ftSearch(index: String, query: String, params: SearchParams): ParameterizedRedisCommand<SearchResult>

    func ftSpellCheck(index: String, query: String): ParameterizedRedisCommand<ArrayList<SpellCheckResult>>

    func ftSpellCheck(
        index: String,
        query: String,
        params: SpellCheckParams
    ): ParameterizedRedisCommand<ArrayList<SpellCheckResult>>

    func ftSynDump(index: String): ParameterizedRedisCommand<HashMap<String, ArrayList<String>>>

    func ftSynUpdate(index: String, synonymGroupId: String, terms: Array<String>): ParameterizedRedisCommand<String>

    func ftSynUpdate(
        index: String,
        synonymGroupId: String,
        terms: Array<String>,
        skipInitialScan: Bool
    ): ParameterizedRedisCommand<String>

    func ftTagVals(index: String, fieldName: String): ParameterizedRedisCommand<HashSet<String>>
}

/**
 * FT.CREATE 中索引的数据类型
 */
public enum SearchIndexDataType <: ProtocolKeyword {
    | HASH
    | JSON

    public func getBytes(): Array<Byte> {
        return name().toArray()
    }

    public func name(): String {
        match (this) {
            case HASH => "HASH"
            case JSON => "JSON"
        }
    }
}

/**
 * FT.CREATE SCHEMA 中字段的类型
 */
public enum SearchSchemaFieldType <: ProtocolKeyword {
    | TEXT
    | TAG
    | NUMERIC
    | GEO
    | GEOSHAPE
    | VECTOR

    public func getBytes(): Array<Byte> {
        return name().toArray()
    }

    public func name(): String {
        match (this) {
            case TEXT => "TEXT"
            case TAG => "TAG"
            case NUMERIC => "NUMERIC"
            case GEO => "GEO"
            case GEOSHAPE => "GEOSHAPE"
            case VECTOR => "VECTOR"
        }
    }
}

/**
 * VECTOR 字段的向量索引算法
 */
public enum SearchVectorAlgorithm <: ProtocolKeyword {
    | FLAT
    | HNSW

    public func getBytes(): Array<Byte> {
        return name().toArray()
    }

    public func name(): String {
        match (this) {
            case FLAT => "FLAT"
            case HNSW => "HNSW"
        }
    }
}

/**
 * GEOSHAPE 字段的坐标系
 */
public enum SearchGeoShapeCoordSystem <: ProtocolKeyword {
    | SPHERICAL
    | FLAT

    public func getBytes(): Array<Byte> {
        return name().toArray()
    }

    public func name(): String {
        match (this) {
            case SPHERICAL => "SPHERICAL"
            case FLAT => "FLAT"
        }
    }
}

/**
 * FT.PROFILE 的查询类型
 */
public enum SearchProfileType <: ProtocolKeyword {
    | SEARCH
    | AGGREGATE

    public func getBytes(): Array<Byte> {
        return name().toArray()
    }

    public func name(): String {
        match (this) {
            case SEARCH => "SEARCH"
            case AGGREGATE => "AGGREGATE"
        }
    }
}

/**
 * FT.CREATE SCHEMA 中的字段定义
 */
public class SearchSchemaField <: CompositeArg {
    private let fieldName: String
    private let fieldType: SearchSchemaFieldType
    private var aliasVal: ?String = None
    private var sortableVal: Bool = false
    private var unfVal: Bool = false
    private var noIndexVal: Bool = false
    private var noStemVal: Bool = false
    private var weightVal: ?Float64 = None
    private var separatorVal: ?String = None
    private var caseSensitiveVal: Bool = false
    private var withSuffixTrieVal: Bool = false
    private var indexEmptyVal: Bool = false
    private var indexMissingVal: Bool = false
    private var phoneticVal: ?String = None
    private var geoShapeCoordSystem: ?SearchGeoShapeCoordSystem = None
    private var vectorAlgorithmVal: ?SearchVectorAlgorithm = None
    private var vectorAttributesVal: ?Array<(String, String)> = None

    public init(fieldName: String, fieldType: SearchSchemaFieldType) {
        this.fieldName = fieldName
        this.fieldType = fieldType
    }

    public static func text(fieldName: String): SearchSchemaField {
        return SearchSchemaField(fieldName, SearchSchemaFieldType.TEXT)
    }

    public static func tag(fieldName: String): SearchSchemaField {
        return SearchSchemaField(fieldName, SearchSchemaFieldType.TAG)
    }

    public static func numeric(fieldName: String): SearchSchemaField {
        return SearchSchemaField(fieldName, SearchSchemaFieldType.NUMERIC)
    }

    public static func geo(fieldName: String): SearchSchemaField {
        return SearchSchemaField(fieldName, SearchSchemaFieldType.GEO)
    }

    public static func geoShape(fieldName: String, coordSystem: SearchGeoShapeCoordSystem): SearchSchemaField {
        let field = SearchSchemaField(fieldName, SearchSchemaFieldType.GEOSHAPE)
        field.geoShapeCoordSystem = coordSystem
        return field
    }

    public static func vector(
        fieldName: String,
        algorithm: SearchVectorAlgorithm,
        attributes: Array<(String, String)>
    ): SearchSchemaField {
        let field = SearchSchemaField(fieldName, SearchSchemaFieldType.VECTOR)
        field.vectorAlgorithmVal = algorithm
        field.vectorAttributesVal = attributes
        return field
    }

    public func alias(alias: String): SearchSchemaField {
        this.aliasVal = alias
        return this
    }

    public func sortable(): SearchSchemaField {
        this.sortableVal = true
        return this
    }

    public func unf(): SearchSchemaField {
        this.unfVal = true
        return this
    }

    public func noIndex(): SearchSchemaField {
        this.noIndexVal = true
        return this
    }

    public func noStem(): SearchSchemaField {
        this.noStemVal = true
        return this
    }

    public func weight(weight: Float64): SearchSchemaField {
        this.weightVal = weight
        return this
    }

    public func separator(separator: String): SearchSchemaField {
        this.separatorVal = separator
        return this
    }

    public func caseSensitive(): SearchSchemaField {
        this.caseSensitiveVal = true
        return this
    }

    public func withSuffixTrie(): SearchSchemaField {
        this.withSuffixTrieVal = true
        return this
    }

    public func indexEmpty(): SearchSchemaField {
        this.indexEmptyVal = true
        return this
    }

    public func indexMissing(): SearchSchemaField {
        this.indexMissingVal = true
        return this
    }

    public func phonetic(matcher: String): SearchSchemaField {
        this.phoneticVal = matcher
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        commandArgs.add(fieldName)
        if (let Some(alias) <- aliasVal) {
            commandArgs.add(CommandKeyword.AS).add(alias)
        }
        commandArgs.add(fieldType)

        if (let Some(coordSystem) <- geoShapeCoordSystem) {
            commandArgs.add(coordSystem)
        }

        if (let Some(algorithm) <- vectorAlgorithmVal) {
            commandArgs.add(algorithm)
            if (let Some(attributes) <- vectorAttributesVal) {
                commandArgs.add(attributes.size * 2)
                for ((name, value) in attributes) {
                    commandArgs.add(name).add(value)
                }
            }
        }

        if (let Some(weight) <- weightVal) {
            commandArgs.add(CommandKeyword.WEIGHT).add(weight)
        }

        if (let Some(separator) <- separatorVal) {
            commandArgs.add(CommandKeyword.SEPARATOR).add(separator)
        }

        if (let Some(phonetic) <- phoneticVal) {
            commandArgs.add(CommandKeyword.PHONETIC).add(phonetic)
        }

        if (sortableVal) {
            commandArgs.add(CommandKeyword.SORTABLE)
        }

        if (unfVal) {
            commandArgs.add(CommandKeyword.UNF)
        }

        if (noIndexVal) {
            commandArgs.add(CommandKeyword.NOINDEX)
        }

        if (noStemVal) {
            commandArgs.add(CommandKeyword.NOSTEM)
        }

        if (caseSensitiveVal) {
            commandArgs.add(CommandKeyword.CASESENSITIVE)
        }

        if (withSuffixTrieVal) {
            commandArgs.add(CommandKeyword.WITHSUFFIXTRIE)
        }

        if (indexEmptyVal) {
            commandArgs.add(CommandKeyword.INDEXEMPTY)
        }

        if (indexMissingVal) {
            commandArgs.add(CommandKeyword.INDEXMISSING)
        }
    }
}

/**
 * FT.CREATE 的可选参数
 */
public class SearchCreateParams <: CompositeArg {
    private var onVal: ?SearchIndexDataType = None
    private var prefixesVal: ?Array<String> = None
    private var filterVal: ?String = None
    private var languageVal: ?String = None
    private var languageFieldVal: ?String = None
    private var scoreVal: ?Float64 = None
    private var scoreFieldVal: ?String = None
    private var payloadFieldVal: ?String = None
    private var maxTextFieldsVal: Bool = false
    private var temporaryVal: ?Int64 = None
    private var noOffsetsVal: Bool = false
    private var noHlVal: Bool = false
    private var noFieldsVal: Bool = false
    private var noFreqsVal: Bool = false
    private var stopWordsVal: ?Array<String> = None
    private var skipInitialScanVal: Bool = false

    public func on(dataType: SearchIndexDataType): SearchCreateParams {
        this.onVal = dataType
        return this
    }

    public func prefix(prefixes: Array<String>): SearchCreateParams {
        this.prefixesVal = prefixes
        return this
    }

    public func filter(filter: String): SearchCreateParams {
        this.filterVal = filter
        return this
    }

    public func language(defaultLang: String): SearchCreateParams {
        this.languageVal = defaultLang
        return this
    }

    public func languageField(langAttribute: String): SearchCreateParams {
        this.languageFieldVal = langAttribute
        return this
    }

    public func score(defaultScore: Float64): SearchCreateParams {
        this.scoreVal = defaultScore
        return this
    }

    public func scoreField(scoreAttribute: String): SearchCreateParams {
        this.scoreFieldVal = scoreAttribute
        return this
    }

    public func payloadField(payloadAttribute: String): SearchCreateParams {
        this.payloadFieldVal = payloadAttribute
        return this
    }

    public func maxTextFields(): SearchCreateParams {
        this.maxTextFieldsVal = true
        return this
    }

    public func temporary(seconds: Int64): SearchCreateParams {
        this.temporaryVal = seconds
        return this
    }

    public func noOffsets(): SearchCreateParams {
        this.noOffsetsVal = true
        return this
    }

    public func noHl(): SearchCreateParams {
        this.noHlVal = true
        return this
    }

    public func noFields(): SearchCreateParams {
        this.noFieldsVal = true
        return this
    }

    public func noFreqs(): SearchCreateParams {
        this.noFreqsVal = true
        return this
    }

    public func stopWords(stopWords: Array<String>): SearchCreateParams {
        this.stopWordsVal = stopWords
        return this
    }

    public func skipInitialScan(): SearchCreateParams {
        this.skipInitialScanVal = true
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(dataType) <- onVal) {
            commandArgs.add(CommandKeyword.ON).add(dataType)
        }

        if (let Some(prefixes) <- prefixesVal) {
            commandArgs.add(CommandKeyword.PREFIX).add(prefixes.size)
            for (prefix in prefixes) {
                commandArgs.add(prefix)
            }
        }

        if (let Some(filter) <- filterVal) {
            commandArgs.add("FILTER").add(filter)
        }

        if (let Some(language) <- languageVal) {
            commandArgs.add(CommandKeyword.LANGUAGE).add(language)
        }

        if (let Some(languageField) <- languageFieldVal) {
            commandArgs.add(CommandKeyword.LANGUAGE_FIELD).add(languageField)
        }

        if (let Some(score) <- scoreVal) {
            commandArgs.add(CommandKeyword.SCORE).add(score)
        }

        if (let Some(scoreField) <- scoreFieldVal) {
            commandArgs.add(CommandKeyword.SCORE_FIELD).add(scoreField)
        }

        if (let Some(payloadField) <- payloadFieldVal) {
            commandArgs.add(CommandKeyword.PAYLOAD_FIELD).add(payloadField)
        }

        if (maxTextFieldsVal) {
            commandArgs.add(CommandKeyword.MAXTEXTFIELDS)
        }

        if (let Some(seconds) <- temporaryVal) {
            commandArgs.add(CommandKeyword.TEMPORARY).add(seconds)
        }

        if (noOffsetsVal) {
            commandArgs.add(CommandKeyword.NOOFFSETS)
        }

        if (noHlVal) {
            commandArgs.add(CommandKeyword.NOHL)
        }

        if (noFieldsVal) {
            commandArgs.add(CommandKeyword.NOFIELDS)
        }

        if (noFreqsVal) {
            commandArgs.add(CommandKeyword.NOFREQS)
        }

        if (let Some(stopWords) <- stopWordsVal) {
            commandArgs.add(CommandKeyword.STOPWORDS).add(stopWords.size)
            for (stopWord in stopWords) {
                commandArgs.add(stopWord)
            }
        }

        if (skipInitialScanVal) {
            commandArgs.add(CommandKeyword.SKIPINITIALSCAN)
        }
    }
}

/**
 * FT.SEARCH 的 SUMMARIZE 参数
 */
public class SearchSummarizeParams <: CompositeArg {
    private var fieldsVal: ?Array<String> = None
    private var fragsVal: ?Int64 = None
    private var lenVal: ?Int64 = None
    private var separatorVal: ?String = None

    public func fields(fields: Array<String>): SearchSummarizeParams {
        this.fieldsVal = fields
        return this
    }

    public func frags(frags: Int64): SearchSummarizeParams {
        this.fragsVal = frags
        return this
    }

    public func len(len: Int64): SearchSummarizeParams {
        this.lenVal = len
        return this
    }

    public func separator(separator: String): SearchSummarizeParams {
        this.separatorVal = separator
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        commandArgs.add(CommandKeyword.SUMMARIZE)
        if (let Some(fields) <- fieldsVal) {
            commandArgs.add(CommandKeyword.FIELDS).add(fields.size)
            for (field in fields) {
                commandArgs.add(field)
            }
        }

        if (let Some(frags) <- fragsVal) {
            commandArgs.add(CommandKeyword.FRAGS).add(frags)
        }

        if (let Some(len) <- lenVal) {
            commandArgs.add(CommandKeyword.LEN).add(len)
        }

        if (let Some(separator) <- separatorVal) {
            commandArgs.add(CommandKeyword.SEPARATOR).add(separator)
        }
    }
}

/**
 * FT.SEARCH 的 HIGHLIGHT 参数
 */
public class SearchHighlightParams <: CompositeArg {
    private var fieldsVal: ?Array<String> = None
    private var tagsVal: ?(String, String) = None

    public func fields(fields: Array<String>): SearchHighlightParams {
        this.fieldsVal = fields
        return this
    }

    public func tags(open: String, close: String): SearchHighlightParams {
        this.tagsVal = (open, close)
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        commandArgs.add(CommandKeyword.HIGHLIGHT)
        if (let Some(fields) <- fieldsVal) {
            commandArgs.add(CommandKeyword.FIELDS).add(fields.size)
            for (field in fields) {
                commandArgs.add(field)
            }
        }

        if (let Some((open, close)) <- tagsVal) {
            commandArgs.add(CommandKeyword.TAGS).add(open).add(close)
        }
    }
}

/**
 * FT.SEARCH 的可选参数
 */
public class SearchParams <: CompositeArg {
    private var noContentVal: Bool = false
    private var verbatimVal: Bool = false
    private var noStopWordsVal: Bool = false
    private var withScoresVal: Bool = false
    private var withPayloadsVal: Bool = false
    private let numericFilters = ArrayList<(String, String, String)>()
    private let geoFilters = ArrayList<(String, Float64, Float64, Float64, GeoUnit)>()
    private var inKeysVal: ?Array<String> = None
    private var inFieldsVal: ?Array<String> = None
    private let returnFieldsVal = ArrayList<(String, ?String)>()
    private var summarizeVal: ?SearchSummarizeParams = None
    private var highlightVal: ?SearchHighlightParams = None
    private var slopVal: ?Int64 = None
    private var timeoutVal: ?Int64 = None
    private var inOrderVal: Bool = false
    private var languageVal: ?String = None
    private var expanderVal: ?String = None
    private var scorerVal: ?String = None
    private var sortByVal: ?(String, Bool) = None
    private var limitVal: ?(Int64, Int64) = None
    private let paramsVal = ArrayList<(String, String)>()
    private var dialectVal: ?Int64 = None

    public func noContent(): SearchParams {
        this.noContentVal = true
        return this
    }

    public func verbatim(): SearchParams {
        this.verbatimVal = true
        return this
    }

    public func noStopWords(): SearchParams {
        this.noStopWordsVal = true
        return this
    }

    public func withScores(): SearchParams {
        this.withScoresVal = true
        return this
    }

    public func withPayloads(): SearchParams {
        this.withPayloadsVal = true
        return this
    }

    public func filter(field: String, min: Float64, max: Float64): SearchParams {
        this.numericFilters.add((field, min.toString(), max.toString()))
        return this
    }

    public func filter(field: String, min: String, max: String): SearchParams {
        this.numericFilters.add((field, min, max))
        return this
    }

    public func geoFilter(field: String, lon: Float64, lat: Float64, radius: Float64, unit: GeoUnit): SearchParams {
        this.geoFilters.add((field, lon, lat, radius, unit))
        return this
    }

    public func inKeys(keys: Array<String>): SearchParams {
        this.inKeysVal = keys
        return this
    }

    public func inFields(fields: Array<String>): SearchParams {
        this.inFieldsVal = fields
        return this
    }

    public func returnFields(fields: Array<String>): SearchParams {
        for (field in fields) {
            this.returnFieldsVal.add((field, None<String>))
        }
        return this
    }

    public func returnField(identifier: String, property: String): SearchParams {
        this.returnFieldsVal.add((identifier, property))
        return this
    }

    public func summarize(params: SearchSummarizeParams): SearchParams {
        this.summarizeVal = params
        return this
    }

    public func highlight(params: SearchHighlightParams): SearchParams {
        this.highlightVal = params
        return this
    }

    public func slop(slop: Int64): SearchParams {
        this.slopVal = slop
        return this
    }

    public func timeout(timeout: Int64): SearchParams {
        this.timeoutVal = timeout
        return this
    }

    public func inOrder(): SearchParams {
        this.inOrderVal = true
        return this
    }

    public func language(language: String): SearchParams {
        this.languageVal = language
        return this
    }

    public func expander(expander: String): SearchParams {
        this.expanderVal = expander
        return this
    }

    public func scorer(scorer: String): SearchParams {
        this.scorerVal = scorer
        return this
    }

    public func sortBy(field: String, ascending: Bool): SearchParams {
        this.sortByVal = (field, ascending)
        return this
    }

    public func limit(offset: Int64, num: Int64): SearchParams {
        this.limitVal = (offset, num)
        return this
    }

    public func addParam(name: String, value: String): SearchParams {
        this.paramsVal.add((name, value))
        return this
    }

    public func dialect(dialect: Int64): SearchParams {
        this.dialectVal = dialect
        return this
    }

    public func isNoContent(): Bool {
        return noContentVal
    }

    public func isWithScores(): Bool {
        return withScoresVal
    }

    public func isWithPayloads(): Bool {
        return withPayloadsVal
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (noContentVal) {
            commandArgs.add(CommandKeyword.NOCONTENT)
        }

        if (verbatimVal) {
            commandArgs.add(CommandKeyword.VERBATIM)
        }

        if (noStopWordsVal) {
            commandArgs.add(CommandKeyword.NOSTOPWORDS)
        }

        if (withScoresVal) {
            commandArgs.add(CommandKeyword.WITHSCORES)
        }

        if (withPayloadsVal) {
            commandArgs.add(CommandKeyword.WITHPAYLOADS)
        }

        for ((field, min, max) in numericFilters) {
            commandArgs.add("FILTER").add(field).add(min).add(max)
        }

        for ((field, lon, lat, radius, unit) in geoFilters) {
            commandArgs.add(CommandKeyword.GEOFILTER).add(field).add(lon).add(lat).add(radius)
            unit.buildArgs(commandArgs)
        }

        if (let Some(keys) <- inKeysVal) {
            commandArgs.add(CommandKeyword.INKEYS).add(keys.size)
            for (key in keys) {
                commandArgs.add(key)
            }
        }

        if (let Some(fields) <- inFieldsVal) {
            commandArgs.add(CommandKeyword.INFIELDS).add(fields.size)
            for (field in fields) {
                commandArgs.add(field)
            }
        }

        if (!returnFieldsVal.isEmpty()) {
            // RETURN 的 count 为后续 token 总数：每个 identifier 计 1，带 AS alias 的额外计 2
            var count = 0
            for ((identifier, property) in returnFieldsVal) {
                count++
                if (property.isSome()) {
                    count += 2
                }
            }
            commandArgs.add(CommandKeyword.RETURN).add(count)
            for ((identifier, property) in returnFieldsVal) {
                commandArgs.add(identifier)
                if (let Some(property) <- property) {
                    commandArgs.add(CommandKeyword.AS).add(property)
                }
            }
        }

        if (let Some(summarize) <- summarizeVal) {
            summarize.buildArgs(commandArgs)
        }

        if (let Some(highlight) <- highlightVal) {
            highlight.buildArgs(commandArgs)
        }

        if (let Some(slop) <- slopVal) {
            commandArgs.add(CommandKeyword.SLOP).add(slop)
        }

        if (let Some(timeout) <- timeoutVal) {
            commandArgs.add(CommandKeyword.TIMEOUT).add(timeout)
        }

        if (inOrderVal) {
            commandArgs.add(CommandKeyword.INORDER)
        }

        if (let Some(language) <- languageVal) {
            commandArgs.add(CommandKeyword.LANGUAGE).add(language)
        }

        if (let Some(expander) <- expanderVal) {
            commandArgs.add(CommandKeyword.EXPANDER).add(expander)
        }

        if (let Some(scorer) <- scorerVal) {
            commandArgs.add(CommandKeyword.SCORER).add(scorer)
        }

        if (let Some((field, ascending)) <- sortByVal) {
            commandArgs.add(CommandKeyword.SORTBY).add(field)
            if (ascending) {
                commandArgs.add(CommandKeyword.ASC)
            } else {
                commandArgs.add(CommandKeyword.DESC)
            }
        }

        if (let Some((offset, num)) <- limitVal) {
            commandArgs.add(CommandKeyword.LIMIT).add(offset).add(num)
        }

        if (!paramsVal.isEmpty()) {
            commandArgs.add(CommandKeyword.PARAMS).add(paramsVal.size * 2)
            for ((name, value) in paramsVal) {
                commandArgs.add(name).add(value)
            }
        }

        if (let Some(dialect) <- dialectVal) {
            commandArgs.add(CommandKeyword.DIALECT).add(dialect)
        }
    }
}

/**
 * FT.AGGREGATE 的 GROUPBY 归约函数
 */
public class AggregateReducer <: CompositeArg {
    private let name: String
    private let args: Array<String>
    private var aliasVal: ?String = None

    public init(name: String, args: Array<String>) {
        this.name = name
        this.args = args
    }

    public static func count(): AggregateReducer {
        return AggregateReducer("COUNT", Array<String>())
    }

    public static func countDistinct(property: String): AggregateReducer {
        return AggregateReducer("COUNT_DISTINCT", [property])
    }

    public static func countDistinctish(property: String): AggregateReducer {
        return AggregateReducer("COUNT_DISTINCTISH", [property])
    }

    public static func sum(property: String): AggregateReducer {
        return AggregateReducer("SUM", [property])
    }

    public static func min(property: String): AggregateReducer {
        return AggregateReducer("MIN", [property])
    }

    public static func max(property: String): AggregateReducer {
        return AggregateReducer("MAX", [property])
    }

    public static func avg(property: String): AggregateReducer {
        return AggregateReducer("AVG", [property])
    }

    public static func stddev(property: String): AggregateReducer {
        return AggregateReducer("STDDEV", [property])
    }

    public static func quantile(property: String, quantile: Float64): AggregateReducer {
        return AggregateReducer("QUANTILE", [property, quantile.toString()])
    }

    public static func toList(property: String): AggregateReducer {
        return AggregateReducer("TOLIST", [property])
    }

    public static func firstValue(property: String): AggregateReducer {
        return AggregateReducer("FIRST_VALUE", [property])
    }

    public static func randomSample(property: String, sampleSize: Int64): AggregateReducer {
        return AggregateReducer("RANDOM_SAMPLE", [property, sampleSize.toString()])
    }

    public func alias(alias: String): AggregateReducer {
        this.aliasVal = alias
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        commandArgs.add(CommandKeyword.REDUCE).add(name).add(args.size)
        for (arg in args) {
            commandArgs.add(arg)
        }
        if (let Some(alias) <- aliasVal) {
            commandArgs.add(CommandKeyword.AS).add(alias)
        }
    }
}

/**
 * FT.AGGREGATE 的 GROUPBY 子句
 */
public class AggregateGroup <: CompositeArg {
    private let properties: Array<String>
    private let reducers = ArrayList<AggregateReducer>()

    public init(properties: Array<String>, reducers: Array<AggregateReducer>) {
        this.properties = properties
        for (reducer in reducers) {
            this.reducers.add(reducer)
        }
    }

    public func reduce(reducer: AggregateReducer): AggregateGroup {
        this.reducers.add(reducer)
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        commandArgs.add(CommandKeyword.GROUPBY).add(properties.size)
        for (property in properties) {
            commandArgs.add(property)
        }
        for (reducer in reducers) {
            reducer.buildArgs(commandArgs)
        }
    }
}

/**
 * FT.AGGREGATE 的可选参数
 */
public class AggregateParams <: CompositeArg {
    private var verbatimVal: Bool = false
    private var loadAllVal: Bool = false
    private var loadFieldsVal: ?Array<String> = None
    private var timeoutVal: ?Int64 = None
    private let groupsVal = ArrayList<AggregateGroup>()
    private var sortByVal: ?Array<(String, Bool)> = None
    private var sortByMaxVal: ?Int64 = None
    private let applyVal = ArrayList<(String, String)>()
    private var limitVal: ?(Int64, Int64) = None
    private var filterVal: ?String = None
    private var withCursorVal: Bool = false
    private var cursorCountVal: ?Int64 = None
    private var cursorMaxIdleVal: ?Int64 = None
    private let paramsVal = ArrayList<(String, String)>()
    private var dialectVal: ?Int64 = None
    private var addScoresVal: Bool = false
    private var scorerVal: ?String = None

    public func verbatim(): AggregateParams {
        this.verbatimVal = true
        return this
    }

    public func loadAll(): AggregateParams {
        this.loadAllVal = true
        return this
    }

    public func load(fields: Array<String>): AggregateParams {
        this.loadFieldsVal = fields
        return this
    }

    public func timeout(timeout: Int64): AggregateParams {
        this.timeoutVal = timeout
        return this
    }

    public func groupBy(group: AggregateGroup): AggregateParams {
        this.groupsVal.add(group)
        return this
    }

    public func sortBy(properties: Array<(String, Bool)>): AggregateParams {
        this.sortByVal = properties
        return this
    }

    public func sortByMax(max: Int64): AggregateParams {
        this.sortByMaxVal = max
        return this
    }

    public func apply(expression: String, alias: String): AggregateParams {
        this.applyVal.add((expression, alias))
        return this
    }

    public func limit(offset: Int64, num: Int64): AggregateParams {
        this.limitVal = (offset, num)
        return this
    }

    public func filter(expression: String): AggregateParams {
        this.filterVal = expression
        return this
    }

    public func withCursor(): AggregateParams {
        this.withCursorVal = true
        return this
    }

    public func withCursor(count: Int64): AggregateParams {
        this.withCursorVal = true
        this.cursorCountVal = count
        return this
    }

    public func withCursor(count: Int64, maxIdle: Int64): AggregateParams {
        this.withCursorVal = true
        this.cursorCountVal = count
        this.cursorMaxIdleVal = maxIdle
        return this
    }

    public func addParam(name: String, value: String): AggregateParams {
        this.paramsVal.add((name, value))
        return this
    }

    public func dialect(dialect: Int64): AggregateParams {
        this.dialectVal = dialect
        return this
    }

    public func addScores(): AggregateParams {
        this.addScoresVal = true
        return this
    }

    public func scorer(scorer: String): AggregateParams {
        this.scorerVal = scorer
        return this
    }

    public func isWithCursor(): Bool {
        return withCursorVal
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (verbatimVal) {
            commandArgs.add(CommandKeyword.VERBATIM)
        }

        if (let Some(fields) <- loadFieldsVal) {
            commandArgs.add(CommandKeyword.LOAD).add(fields.size)
            for (field in fields) {
                commandArgs.add(field)
            }
        }

        if (let Some(timeout) <- timeoutVal) {
            commandArgs.add(CommandKeyword.TIMEOUT).add(timeout)
        }

        if (loadAllVal) {
            commandArgs.add(CommandKeyword.LOAD).add("*")
        }

        for (group in groupsVal) {
            group.buildArgs(commandArgs)
        }

        if (let Some(properties) <- sortByVal) {
            commandArgs.add(CommandKeyword.SORTBY).add(properties.size * 2)
            for ((property, ascending) in properties) {
                commandArgs.add(property)
                if (ascending) {
                    commandArgs.add(CommandKeyword.ASC)
                } else {
                    commandArgs.add(CommandKeyword.DESC)
                }
            }
            if (let Some(max) <- sortByMaxVal) {
                commandArgs.add(CommandKeyword.MAX).add(max)
            }
        }

        for ((expression, alias) in applyVal) {
            commandArgs.add(CommandKeyword.APPLY).add(expression).add(CommandKeyword.AS).add(alias)
        }

        if (let Some((offset, num)) <- limitVal) {
            commandArgs.add(CommandKeyword.LIMIT).add(offset).add(num)
        }

        if (let Some(expression) <- filterVal) {
            commandArgs.add("FILTER").add(expression)
        }

        if (withCursorVal) {
            commandArgs.add(CommandKeyword.WITHCURSOR)
            if (let Some(count) <- cursorCountVal) {
                commandArgs.add(CommandKeyword.COUNT).add(count)
            }
            if (let Some(maxIdle) <- cursorMaxIdleVal) {
                commandArgs.add(CommandKeyword.MAXIDLE).add(maxIdle)
            }
        }

        if (!paramsVal.isEmpty()) {
            commandArgs.add(CommandKeyword.PARAMS).add(paramsVal.size * 2)
            for ((name, value) in paramsVal) {
                commandArgs.add(name).add(value)
            }
        }

        if (addScoresVal) {
            commandArgs.add(CommandKeyword.ADDSCORES)
        }

        if (let Some(scorer) <- scorerVal) {
            commandArgs.add(CommandKeyword.SCORER).add(scorer)
        }

        if (let Some(dialect) <- dialectVal) {
            commandArgs.add(CommandKeyword.DIALECT).add(dialect)
        }
    }
}

/**
 * FT.SPELLCHECK 的可选参数
 */
public class SpellCheckParams <: CompositeArg {
    private var distanceVal: ?Int64 = None
    private let includeDicts = ArrayList<String>()
    private let excludeDicts = ArrayList<String>()
    private var dialectVal: ?Int64 = None

    public func distance(distance: Int64): SpellCheckParams {
        this.distanceVal = distance
        return this
    }

    public func includeTerm(dict: String): SpellCheckParams {
        this.includeDicts.add(dict)
        return this
    }

    public func excludeTerm(dict: String): SpellCheckParams {
        this.excludeDicts.add(dict)
        return this
    }

    public func dialect(dialect: Int64): SpellCheckParams {
        this.dialectVal = dialect
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(distance) <- distanceVal) {
            commandArgs.add(CommandKeyword.DISTANCE).add(distance)
        }

        for (dict in includeDicts) {
            commandArgs.add(CommandKeyword.TERMS).add(CommandKeyword.INCLUDE).add(dict)
        }

        for (dict in excludeDicts) {
            commandArgs.add(CommandKeyword.TERMS).add(CommandKeyword.EXCLUDE).add(dict)
        }

        if (let Some(dialect) <- dialectVal) {
            commandArgs.add(CommandKeyword.DIALECT).add(dialect)
        }
    }
}

/**
 * FT.SEARCH 命中的文档
 */
public class SearchDocument <: ToString {
    public var id: String = ""
    public var score: ?Float64 = None
    public var payload: ?String = None
    public var properties: HashMap<String, ?String> = HashMap<String, ?String>()

    public init() {
    }

    public init(id: String, score: ?Float64, payload: ?String, properties: HashMap<String, ?String>) {
        this.id = id
        this.score = score
        this.payload = payload
        this.properties = properties
    }

    public func getId(): String {
        return id
    }

    public func getScore(): ?Float64 {
        return score
    }

    public func getPayload(): ?String {
        return payload
    }

    public func getProperties(): HashMap<String, ?String> {
        return properties
    }

    public func getProperty(name: String): ?String {
        if (let Some(value) <- properties.get(name)) {
            return value
        }
        return None
    }

    public func toString(): String {
        return "SearchDocument{id=${id}, score=${score}, payload=${payload}, properties=${properties}}"
    }
}

/**
 * FT.SEARCH 的搜索结果
 */
public class SearchResult <: ToString {
    public var totalResults: Int64 = 0
    public var documents = ArrayList<SearchDocument>()

    public init() {
    }

    public init(totalResults: Int64, documents: ArrayList<SearchDocument>) {
        this.totalResults = totalResults
        this.documents = documents
    }

    public func getTotalResults(): Int64 {
        return totalResults
    }

    public func getDocuments(): ArrayList<SearchDocument> {
        return documents
    }

    public func toString(): String {
        return "SearchResult{totalResults=${totalResults}, documents=${documents}}"
    }
}

/**
 * FT.AGGREGATE / FT.CURSOR READ 的聚合结果
 */
public class AggregateResult <: ToString {
    public var totalResults: Int64 = 0
    public var rows = ArrayList<HashMap<String, ?String>>()
    public var cursorId: Int64 = 0

    public init() {
    }

    public init(totalResults: Int64, rows: ArrayList<HashMap<String, ?String>>, cursorId: Int64) {
        this.totalResults = totalResults
        this.rows = rows
        this.cursorId = cursorId
    }

    public func getTotalResults(): Int64 {
        return totalResults
    }

    public func getRows(): ArrayList<HashMap<String, ?String>> {
        return rows
    }

    public func getCursorId(): Int64 {
        return cursorId
    }

    public func toString(): String {
        return "AggregateResult{totalResults=${totalResults}, rows=${rows}, cursorId=${cursorId}}"
    }
}

/**
 * FT.SPELLCHECK 单个错拼词条的纠错建议
 */
public class SpellCheckResult <: ToString {
    public var term: String = ""
    public var suggestions = ArrayList<(Float64, String)>()

    public init() {
    }

    public init(term: String, suggestions: ArrayList<(Float64, String)>) {
        this.term = term
        this.suggestions = suggestions
    }

    public func getTerm(): String {
        return term
    }

    public func getSuggestions(): ArrayList<(Float64, String)> {
        return suggestions
    }

    public func toString(): String {
        let builder = StringBuilder()
        builder.append("SpellCheckResult{term=${term}, suggestions=[")
        var first = true
        for ((score, suggestion) in suggestions) {
            if (!first) {
                builder.append(", ")
            }
            builder.append("(${score}, ${suggestion})")
            first = false
        }
        builder.append("]}")
        return builder.toString()
    }
}

/**
 * FT.PROFILE 的结果，包含查询结果与性能分析信息
 */
public class SearchProfileResult <: ToString {
    public var results: ?Any = None
    public var profile: HashMap<String, Any> = HashMap<String, Any>()

    public init() {
    }

    public init(results: ?Any, profile: HashMap<String, Any>) {
        this.results = results
        this.profile = profile
    }

    public func getResults(): ?Any {
        return results
    }

    public func getProfile(): HashMap<String, Any> {
        return profile
    }

    public func toString(): String {
        let builder = StringBuilder()
        builder.append("SearchProfileResult{results=")
        if (let Some(results) <- results) {
            builder.append("present")
        } else {
            builder.append("None")
        }
        builder.append(", profile=")
        builder.append(profile.size.toString())
        builder.append(" entries}")
        return builder.toString()
    }
}
