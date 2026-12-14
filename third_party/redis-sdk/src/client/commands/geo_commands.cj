/**
 * Copyright 2024 Beijing Baolande Software Corporation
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

public interface GeoCommands {
    func geoadd(key: String, longitude: Float64, latitude: Float64, member: String): Int64

    func geoadd(key: String, memberCoordinateMap: Map<String, GeoCoordinate>, params: GeoAddParams): Int64

    func geoadd(key: String, memberCoordinateMap: Map<String, GeoCoordinate>): Int64

    func geodist(key: String, member1: String, member2: String, geoUnit: GeoUnit): ?Float64

    func geodist(key: String, member1: String, member2: String): ?Float64

    func geohash(key: String, members: Array<String>): ArrayList<?String>

    func geopos(key: String, members: Array<String>): ArrayList<?GeoCoordinate>

    func georadius(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit,
        params: GeoRadiusParam
    ): ArrayList<GeoRadiusResponse>

    func georadius(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit
    ): ArrayList<GeoRadiusResponse>

    func georadiusStore(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit,
        store: GeoRadiusStoreParam,
        params: GeoRadiusParam
    ): Int64

    func georadiusStore(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit,
        store: GeoRadiusStoreParam
    ): Int64

    func georadiusReadonly(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit,
        params: GeoRadiusParam
    ): ArrayList<GeoRadiusResponse>

    func georadiusReadonly(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit
    ): ArrayList<GeoRadiusResponse>

    func georadiusByMember(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ArrayList<GeoRadiusResponse>

    func georadiusByMember(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit
    ): ArrayList<GeoRadiusResponse>

    func georadiusByMemberStore(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam,
        params: GeoRadiusParam
    ): Int64

    func georadiusByMemberStore(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam
    ): Int64

    func georadiusByMemberReadonly(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ArrayList<GeoRadiusResponse>

    func georadiusByMemberReadonly(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit
    ): ArrayList<GeoRadiusResponse>

    func geosearch(key: String, member: String, radius: Float64, unit: GeoUnit): ArrayList<GeoRadiusResponse>

    func geosearch(key: String, coord: GeoCoordinate, radius: Float64, unit: GeoUnit): ArrayList<GeoRadiusResponse>

    func geosearch(key: String, member: String, width: Float64, height: Float64, unit: GeoUnit): ArrayList<GeoRadiusResponse>

    func geosearch(key: String, coord: GeoCoordinate, width: Float64, height: Float64, unit: GeoUnit): ArrayList<GeoRadiusResponse>

    func geosearch(key: String, params: GeoSearchParam): ArrayList<GeoRadiusResponse>

    func geosearchStore(dest: String, src: String, member: String, radius: Float64, unit: GeoUnit): Int64

    func geosearchStore(dest: String, src: String, coord: GeoCoordinate, radius: Float64, unit: GeoUnit): Int64

    func geosearchStore(dest: String, src: String, member: String, width: Float64, height: Float64, unit: GeoUnit): Int64

    func geosearchStore(
        dest: String,
        src: String,
        coord: GeoCoordinate,
        width: Float64,
        height: Float64,
        unit: GeoUnit
    ): Int64

    func geosearchStore(dest: String, src: String, params: GeoSearchParam): Int64

    func geosearchStoreStoreDist(dest: String, src: String, params: GeoSearchParam): Int64
}

public interface GeoCommandsBuilder {
    func geoadd(key: String, longitude: Float64, latitude: Float64, member: String): ParameterizedRedisCommand<Int64>

    func geoadd(key: String, memberCoordinateMap: Map<String, GeoCoordinate>, params: GeoAddParams): ParameterizedRedisCommand<Int64>

    func geoadd(key: String, memberCoordinateMap: Map<String, GeoCoordinate>): ParameterizedRedisCommand<Int64>

    func geodist(key: String, member1: String, member2: String, unit: GeoUnit): ParameterizedRedisCommand<?Float64>

    func geodist(key: String, member1: String, member2: String): ParameterizedRedisCommand<?Float64>

    func geohash(key: String, members: Array<String>): ParameterizedRedisCommand<ArrayList<?String>>

    func geopos(key: String, members: Array<String>): ParameterizedRedisCommand<ArrayList<?GeoCoordinate>>

    func georadius(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func georadius(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func georadiusStore(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<Int64>

    func georadiusStore(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam
    ): ParameterizedRedisCommand<Int64>

    func georadiusReadonly(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func georadiusReadonly(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func georadiusByMember(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func georadiusByMember(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func georadiusByMemberStore(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<Int64>

    func georadiusByMemberStore(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam
    ): ParameterizedRedisCommand<Int64>

    func georadiusByMemberReadonly(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func georadiusByMemberReadonly(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func geosearch(key: String, member: String, radius: Float64, unit: GeoUnit): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func geosearch(key: String, coord: GeoCoordinate, radius: Float64, unit: GeoUnit): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func geosearch(key: String, member: String, width: Float64, height: Float64, unit: GeoUnit): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func geosearch(key: String, coord: GeoCoordinate, width: Float64, height: Float64, unit: GeoUnit): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func geosearch(key: String, params: GeoSearchParam): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>

    func geosearchStore(dest: String, key: String, member: String, radius: Float64, unit: GeoUnit): ParameterizedRedisCommand<Int64>

    func geosearchStore(dest: String, key: String, coord: GeoCoordinate, radius: Float64, unit: GeoUnit): ParameterizedRedisCommand<Int64>

    func geosearchStore(dest: String, key: String, member: String, width: Float64, height: Float64, unit: GeoUnit): ParameterizedRedisCommand<Int64>

    func geosearchStore(
        dest: String,
        key: String,
        coord: GeoCoordinate,
        width: Float64,
        height: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<Int64>

    func geosearchStore(dest: String, key: String, params: GeoSearchParam): ParameterizedRedisCommand<Int64>

    func geosearchStoreStoreDist(dest: String, key: String, params: GeoSearchParam): ParameterizedRedisCommand<Int64>
}

public class GeoRadiusStoreParam <: CompositeArg {
    private var storeVal = false
    private var storeDistVal = false
    private var key: ?String = None

    public func store(key: String): GeoRadiusStoreParam {
        storeVal = true
        this.key = key
        return this
    }

    public func storeDist(key: String): GeoRadiusStoreParam {
        storeDistVal = true
        this.key = key
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(key) <- key) {
            if (storeDistVal) {
                commandArgs.add(CommandKeyword.STOREDIST).key(key)
            } else if (storeVal) {
                commandArgs.add(CommandKeyword.STORE).key(key)
            }
        }
    }
}

public class GeoRadiusResponse <: ToString {
    private var member: String
    private var distance: ?Float64 = None
    private var coordinate: ?GeoCoordinate = None
    private var rawScore: ?Int64 = None

    public init(member: String) {
        this.member = member
    }

    public func setRawScore(rawScore: Int64) {
        this.rawScore = rawScore
    }

    public func getRawScore(): ?Int64 {
        return rawScore
    }

    public func setCoordinate(coordinate: GeoCoordinate) {
        this.coordinate = coordinate
    }

    public func getCoordinate(): ?GeoCoordinate {
        return coordinate
    }

    public func setDistance(distance: Float64) {
        this.distance = distance
    }

    public func getDistance(): ?Float64 {
        return distance
    }

    public func getMember(): String {
        return member
    }

    public func toString(): String {
        var res = "[${member}"
        if (let Some(distance) <- distance) {
            res += ",${distance}"
        }
        if (let Some(coordinate) <- coordinate) {
            res += ",${coordinate}"
        }
        if (let Some(rawScore) <- rawScore) {
            res += ",${rawScore}"
        }
        res += "]"
        return res
    }
}

public class GeoCoordinate <: ToString & Equatable<GeoCoordinate> {
    public GeoCoordinate(let longitude: Float64, let latitude: Float64) {
    }

    public func getLongitude(): Float64 {
        return longitude
    }

    public func getLatitude(): Float64 {
        return latitude
    }

    public func toTuple(): (Float64, Float64) {
        return (longitude, latitude)
    }

    public func toString(): String {
        return "(${longitude}, ${latitude})"
    }

    public operator func ==(that: GeoCoordinate): Bool {
        return this.getLongitude() == that.getLongitude() && this.getLatitude() == that.getLatitude()
    }

    public operator func !=(that: GeoCoordinate): Bool {
        return this.getLongitude() != that.getLongitude() || this.getLatitude() != that.getLatitude()
    }
}

public class GeoSearchParam <: CompositeArg {
    private var member: ?String = None
    private var coord: ?GeoCoordinate = None

    private var radius: ?Float64 = None
    private var width: ?Float64 = None
    private var height: ?Float64 = None
    private var geoUnit: ?GeoUnit = None

    private var withCoordVal = false
    private var withDistVal = false
    private var withHashVal = false

    private var countVal: ?Int64 = None
    private var anyVal = false
    private var sortingOrder: ?CommandKeyword = None

    public init() {
    }

    public func fromMember(member: String): GeoSearchParam {
        this.member = member
        return this
    }

    public func fromLonLat(coord: GeoCoordinate): GeoSearchParam {
        this.coord = coord
        return this
    }

    public func byRadius(radius: Float64, unit: GeoUnit): GeoSearchParam {
        this.radius = radius
        this.geoUnit = unit
        return this
    }

    public func byBox(width: Float64, height: Float64, unit: GeoUnit): GeoSearchParam {
        this.width = width
        this.height = height
        this.geoUnit = unit
        return this
    }

    public func withCoord(): GeoSearchParam {
        this.withCoordVal = true
        return this
    }

    public func withDist(): GeoSearchParam {
        this.withDistVal = true
        return this
    }

    public func withHash(): GeoSearchParam {
        this.withHashVal = true
        return this
    }

    public func sortAscending(): GeoSearchParam {
        sortingOrder = CommandKeyword.ASC
        return this
    }

    public func sortDescending(): GeoSearchParam {
        sortingOrder = CommandKeyword.DESC
        return this
    }

    public func count(count: Int64): GeoSearchParam {
        countVal = count
        return this
    }

    public func count(count: Int64, any: Bool): GeoSearchParam {
        countVal = count
        this.anyVal = any
        return this
    }

    public func any(): GeoSearchParam {
        if (let None <- countVal) {
            throw RedisException("COUNT must be set before ANY to be set")
        }
        anyVal = true
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (let Some(member) <- member) {
            commandArgs.add(CommandKeyword.FROMMEMBER).add(member)
        } else if (let Some(coord) <- coord) {
            commandArgs.add(CommandKeyword.FROMLONLAT).add(coord.getLongitude()).add(coord.getLatitude())
        }

        if (let Some(radius) <- radius) {
            commandArgs.add(CommandKeyword.BYRADIUS).add(radius)
        } else if (let Some(width) <- width) {
            if (let Some(height) <- height) {
                commandArgs.add(CommandKeyword.BYBOX).add(width).add(height)
            }
        }

        if (let Some(geoUnit) <- geoUnit) {
            geoUnit.buildArgs(commandArgs)
        }

        if (withCoordVal) {
            commandArgs.add(CommandKeyword.WITHCOORD)
        }

        if (withDistVal) {
            commandArgs.add(CommandKeyword.WITHDIST)
        }

        if (withHashVal) {
            commandArgs.add(CommandKeyword.WITHHASH)
        }

        if (let Some(countVal) <- countVal) {
            commandArgs.add(CommandKeyword.COUNT).add(countVal)
            if (anyVal) {
                commandArgs.add(CommandKeyword.ANY)
            }
        }

        if (let Some(sortingOrder) <- sortingOrder) {
            commandArgs.add(sortingOrder)
        }
    }
}

public enum GeoUnit <: CompositeArg {
    M | KM | MI | FT

    public func buildArgs(commandArgs: CommandArgs): Unit {
        match (this) {
            case M => commandArgs.add("m")
            case KM => commandArgs.add("km")
            case MI => commandArgs.add("mi")
            case FT => commandArgs.add("ft")
        }
    }
}

public class GeoRadiusParam <: CompositeArg {
    private var withCoordVal = false
    private var withDistVal = false
    private var withHashVal = false

    private var countVal: ?Int64 = None
    private var anyVal = false
    private var sortingOrder: ?CommandKeyword = None

    public init() {
    }

    public func withCoord(): GeoRadiusParam {
        withCoordVal = true
        return this
    }

    public func withDist(): GeoRadiusParam {
        withDistVal = true
        return this
    }

    public func withHash(): GeoRadiusParam {
        withHashVal = true
        return this
    }

    public func sortAscending(): GeoRadiusParam {
        sortingOrder = CommandKeyword.ASC
        return this
    }

    public func sortDescending(): GeoRadiusParam {
        sortingOrder = CommandKeyword.DESC
        return this
    }

    public func count(count: Int64): GeoRadiusParam {
        countVal = count
        return this
    }

    public func count(count: Int64, any: Bool): GeoRadiusParam {
        countVal = count
        this.anyVal = any
        return this
    }

    public func any(): GeoRadiusParam {
        if (let None <- countVal) {
            throw RedisException("COUNT must be set before ANY to be set")
        }
        anyVal = true
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (withCoordVal) {
            commandArgs.add(CommandKeyword.WITHCOORD)
        }

        if (withDistVal) {
            commandArgs.add(CommandKeyword.WITHDIST)
        }

        if (withHashVal) {
            commandArgs.add(CommandKeyword.WITHHASH)
        }

        if (let Some(countVal) <- countVal) {
            commandArgs.add(CommandKeyword.COUNT).add(countVal)
            if (anyVal) {
                commandArgs.add(CommandKeyword.ANY)
            }
        }

        if (let Some(sortingOrder) <- sortingOrder) {
            commandArgs.add(sortingOrder)
        }
    }
}

public class GeoAddParams <: CompositeArg {
    private var nxVal = false
    private var xxVal = false
    private var chVal = false

    public init() {
    }

    public func nx(): GeoAddParams {
        nxVal = true
        return this
    }

    public func xx(): GeoAddParams {
        xxVal = true
        return this
    }

    public func ch(): GeoAddParams {
        chVal = true
        return this
    }

    public func buildArgs(commandArgs: CommandArgs): Unit {
        if (nxVal) {
            commandArgs.add(CommandKeyword.NX)
        } else if (xxVal) {
            commandArgs.add(CommandKeyword.XX)
        }

        if (chVal) {
            commandArgs.add(CommandKeyword.CH)
        }
    }
}
