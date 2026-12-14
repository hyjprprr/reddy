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

package redis_sdk.client.commands.impl

public class GeospatialCommandsBuilderImpl <: GeoCommandsBuilder {
    public func geoadd(key: String, longitude: Float64, latitude: Float64, member: String): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        commandArgs.add(longitude).add(latitude).add(member)
        return ParameterizedRedisCommand<Int64>(CommandType.GEOADD, commandArgs, ResponseBuilderFactory.integerBuilder)
    }

    public func geoadd(key: String, memberCoordinateMap: Map<String, GeoCoordinate>, params: GeoAddParams): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)
        params.buildArgs(commandArgs)

        let itMap = memberCoordinateMap.iterator()
        while (let Some((member, coord)) <- itMap.next()) {
            commandArgs.add(coord.getLongitude()).add(coord.getLatitude()).add(member)
        }

        return ParameterizedRedisCommand<Int64>(CommandType.GEOADD, commandArgs, ResponseBuilderFactory.integerBuilder)
    }

    public func geoadd(key: String, memberCoordinateMap: Map<String, GeoCoordinate>): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key)

        let itMap = memberCoordinateMap.iterator()
        while (let Some((member, coord)) <- itMap.next()) {
            commandArgs.add(coord.getLongitude()).add(coord.getLatitude()).add(member)
        }

        return ParameterizedRedisCommand<Int64>(CommandType.GEOADD, commandArgs, ResponseBuilderFactory.integerBuilder)
    }

    public func geodist(key: String, member1: String, member2: String, unit: GeoUnit): ParameterizedRedisCommand<?Float64> {
        let commandArgs = CommandArgs().key(key).add(member1).add(member2)
        unit.buildArgs(commandArgs)
        return ParameterizedRedisCommand<?Float64>(
            CommandType.GEODIST,
            commandArgs,
            ResponseBuilderFactory.nillableDoubleBuilder
        )
    }

    public func geodist(key: String, member1: String, member2: String): ParameterizedRedisCommand<?Float64> {
        let commandArgs = CommandArgs().key(key).add(member1).add(member2)
        return ParameterizedRedisCommand<?Float64>(
            CommandType.GEODIST,
            commandArgs,
            ResponseBuilderFactory.nillableDoubleBuilder
        )
    }

    public func geohash(key: String, members: Array<String>): ParameterizedRedisCommand<ArrayList<?String>> {
        let commandArgs = CommandArgs().key(key)
        for (member in members) {
            commandArgs.add(member)
        }
        return ParameterizedRedisCommand<ArrayList<?String>>(
            CommandType.GEOHASH,
            commandArgs,
            ResponseBuilderFactory.listOfNillableStringBuilder
        )
    }

    public func geopos(key: String, members: Array<String>): ParameterizedRedisCommand<ArrayList<?GeoCoordinate>> {
        let commandArgs = CommandArgs().key(key)
        for (member in members) {
            commandArgs.add(member)
        }

        return ParameterizedRedisCommand<ArrayList<?GeoCoordinate>>(
            CommandType.GEOPOS,
            commandArgs,
            ListOfNillableDoubleTupleResponseBuilder()
        )
    }

    public func georadius(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs().key(key).add(longitude).add(latitude).add(radius)
        unit.buildArgs(commandArgs)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEORADIUS,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func georadius(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs().key(key).add(longitude).add(latitude).add(radius)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEORADIUS,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func georadiusStore(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(longitude).add(latitude).add(radius)
        unit.buildArgs(commandArgs)
        params.buildArgs(commandArgs)
        store.buildArgs(commandArgs)
        return ParameterizedRedisCommand<Int64>(
            CommandType.GEORADIUS,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func georadiusStore(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam
    ): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(longitude).add(latitude).add(radius)
        unit.buildArgs(commandArgs)
        store.buildArgs(commandArgs)
        return ParameterizedRedisCommand<Int64>(
            CommandType.GEORADIUS,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func georadiusReadonly(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs().key(key).add(longitude).add(latitude).add(radius)
        unit.buildArgs(commandArgs)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEORADIUS_RO,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func georadiusReadonly(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs().key(key).add(longitude).add(latitude).add(radius)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEORADIUS_RO,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func georadiusByMember(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs().key(key).add(member).add(radius)
        unit.buildArgs(commandArgs)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEORADIUSBYMEMBER,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func georadiusByMember(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs().key(key).add(member).add(radius)
        unit.buildArgs(commandArgs)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEORADIUSBYMEMBER,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func georadiusByMemberStore(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(member).add(radius)
        unit.buildArgs(commandArgs)
        params.buildArgs(commandArgs)
        store.buildArgs(commandArgs)
        return ParameterizedRedisCommand<Int64>(
            CommandType.GEORADIUSBYMEMBER,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func georadiusByMemberStore(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam
    ): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(key).add(member).add(radius)
        unit.buildArgs(commandArgs)
        store.buildArgs(commandArgs)
        return ParameterizedRedisCommand<Int64>(
            CommandType.GEORADIUSBYMEMBER,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func georadiusByMemberReadonly(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs().key(key).add(member).add(radius)
        unit.buildArgs(commandArgs)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEORADIUSBYMEMBER_RO,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func georadiusByMemberReadonly(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs().key(key).add(member).add(radius)
        unit.buildArgs(commandArgs)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEORADIUSBYMEMBER_RO,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func geosearch(key: String, member: String, radius: Float64, unit: GeoUnit): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs()
            .key(key)
            .add(CommandKeyword.FROMMEMBER)
            .add(member)
            .add(CommandKeyword.BYRADIUS)
            .add(radius)
        unit.buildArgs(commandArgs)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEOSEARCH,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func geosearch(key: String, coord: GeoCoordinate, radius: Float64, unit: GeoUnit): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs()
            .key(key)
            .add(CommandKeyword.FROMLONLAT)
            .add(coord.getLongitude())
            .add(coord.getLatitude())
            .add(CommandKeyword.BYRADIUS)
            .add(radius)
        unit.buildArgs(commandArgs)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEOSEARCH,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func geosearch(key: String, member: String, width: Float64, height: Float64, unit: GeoUnit): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs()
            .key(key)
            .add(CommandKeyword.FROMMEMBER)
            .add(member)
            .add(CommandKeyword.BYBOX)
            .add(width)
            .add(height)
        unit.buildArgs(commandArgs)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEOSEARCH,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func geosearch(key: String, coord: GeoCoordinate, width: Float64, height: Float64, unit: GeoUnit): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs()
            .key(key)
            .add(CommandKeyword.FROMLONLAT)
            .add(coord.getLongitude())
            .add(coord.getLatitude())
            .add(CommandKeyword.BYBOX)
            .add(width)
            .add(height)
        unit.buildArgs(commandArgs)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEOSEARCH,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func geosearch(key: String, params: GeoSearchParam): ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>> {
        let commandArgs = CommandArgs().key(key)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<ArrayList<GeoRadiusResponse>>(
            CommandType.GEOSEARCH,
            commandArgs,
            ListOfGeoRadiusResponseBuilder()
        )
    }

    public func geosearchStore(dest: String, src: String, member: String, radius: Float64, unit: GeoUnit): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs()
            .key(dest)
            .key(src)
            .add(CommandKeyword.FROMMEMBER)
            .add(member)
            .add(CommandKeyword.BYRADIUS)
            .add(radius)
        unit.buildArgs(commandArgs)
        return ParameterizedRedisCommand<Int64>(
            CommandType.GEOSEARCHSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func geosearchStore(dest: String, src: String, coord: GeoCoordinate, radius: Float64, unit: GeoUnit): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs()
            .key(dest)
            .key(src)
            .add(CommandKeyword.FROMLONLAT)
            .add(coord.getLongitude())
            .add(coord.getLatitude())
            .add(CommandKeyword.BYRADIUS)
            .add(radius)
        unit.buildArgs(commandArgs)
        return ParameterizedRedisCommand<Int64>(
            CommandType.GEOSEARCHSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func geosearchStore(dest: String, src: String, member: String, width: Float64, height: Float64, unit: GeoUnit): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs()
            .key(dest)
            .key(src)
            .add(CommandKeyword.FROMMEMBER)
            .add(member)
            .add(CommandKeyword.BYBOX)
            .add(width)
            .add(height)
        unit.buildArgs(commandArgs)
        return ParameterizedRedisCommand<Int64>(
            CommandType.GEOSEARCHSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func geosearchStore(
        dest: String,
        src: String,
        coord: GeoCoordinate,
        width: Float64,
        height: Float64,
        unit: GeoUnit
    ): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs()
            .key(dest)
            .key(src)
            .add(CommandKeyword.FROMLONLAT)
            .add(coord.getLongitude())
            .add(coord.getLatitude())
            .add(CommandKeyword.BYBOX)
            .add(width)
            .add(height)
        unit.buildArgs(commandArgs)
        return ParameterizedRedisCommand<Int64>(
            CommandType.GEOSEARCHSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func geosearchStore(dest: String, src: String, params: GeoSearchParam): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(dest).key(src)
        params.buildArgs(commandArgs)
        return ParameterizedRedisCommand<Int64>(
            CommandType.GEOSEARCHSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }

    public func geosearchStoreStoreDist(dest: String, src: String, params: GeoSearchParam): ParameterizedRedisCommand<Int64> {
        let commandArgs = CommandArgs().key(dest).key(src)
        params.buildArgs(commandArgs)
        commandArgs.add(CommandKeyword.STOREDIST)
        return ParameterizedRedisCommand<Int64>(
            CommandType.GEOSEARCHSTORE,
            commandArgs,
            ResponseBuilderFactory.integerBuilder
        )
    }
}

public class GeoRadiusResponseBuilder <: ResponseBuilder<GeoRadiusResponse> {
    public func build(message: RedisMessage): GeoRadiusResponse {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let children = message.getValue()
            if (let Some(children) <- children) {
                let member = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(0),
                    RedisMessageType.BULK_STRINGS
                )

                let response = GeoRadiusResponse(ResponseBuilderFactory.stringBuilder.build(member))

                for (i in 1..children.size) {
                    let item = children.get(i).getOrThrow()
                    if (let Some(item) <- (item as ArraysRedisMessage)) {
                        response.setCoordinate(GeoCoordinateResponseBuilder().build(item))
                    } else if (let Some(item) <- (item as IntegerRedisMessage)) {
                        response.setRawScore(ResponseBuilderFactory.integerBuilder.build(item))
                    } else {
                        response.setDistance(ResponseBuilderFactory.doubleBuilder.build(item))
                    }
                }
                return response
            }

            throw RedisException("Incompatible type, nil arrays is not the expect type")
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Unsupported message type: ${message.getType()}")
    }
}

public class ListOfGeoRadiusResponseBuilder <: ResponseBuilder<ArrayList<GeoRadiusResponse>> {
    public func build(message: RedisMessage): ArrayList<GeoRadiusResponse> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let results = ArrayList<GeoRadiusResponse>()
            if (message.isNull() || message.getSize() == 0) {
                return results
            }

            let children = message.getValue()
            if (let Some(children) <- children) {
                for (item in children) {
                    if (let Some(item) <- (item as ArraysRedisMessage)) {
                        results.add(GeoRadiusResponseBuilder().build(item))
                    } else if (let Some(item) <- (item as BulkStringRedisMessage)) {
                        results.add(GeoRadiusResponse(ResponseBuilderFactory.stringBuilder.build(item)))
                    }
                }
            }
            return results
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Unsupported message type: ${message.getType()}")
    }
}

public class GeoCoordinateResponseBuilder <: ResponseBuilder<GeoCoordinate> {
    public func build(message: RedisMessage): GeoCoordinate {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let children = message.getValue()
            if (let Some(children) <- children) {
                if (children.size != 2) {
                    throw RedisException(
                        "Incompatible type, wrong size of ArraysRedisMessage, expect 2 but ${children.size}")
                }

                var key = 0.0
                let keyMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(0),
                    RedisMessageType.DOUBLES
                )
                if (let Some(keyMesage) <- (keyMessage as DoubleRedisMessage)) {
                    key = keyMesage.getValue()
                } else if (let Some(keyMesage) <- (keyMessage as BulkStringRedisMessage)) {
                    if (let Some(value) <- keyMesage.getStringValue()) {
                        key = Float64.parse(value)
                    } else {
                        throw RedisException("Incompatible type, nil double message")
                    }
                } else {
                    throw RedisException(
                        "Incompatible type, expected first message's type: ${RedisMessageType.DOUBLES}, but ${keyMessage.getType()}"
                    )
                }

                let valueDoubleMessage = ResponseBuilderHelper.getRedisMessageOrThrow(
                    children.get(1),
                    RedisMessageType.DOUBLES
                )
                if (let Some(valueMessage) <- (valueDoubleMessage as DoubleRedisMessage)) {
                    return GeoCoordinate(key, valueMessage.getValue())
                } else if (let Some(valueMessage) <- (valueDoubleMessage as BulkStringRedisMessage)) {
                    if (let Some(value) <- valueMessage.getStringValue()) {
                        return GeoCoordinate(key, Float64.parse(value))
                    } else {
                        throw RedisException("Incompatible type, nil double message")
                    }
                } else {
                    throw RedisException(
                        "Incompatible type, expected second message's type: ${RedisMessageType.DOUBLES}, but ${valueDoubleMessage.getType()}"
                    )
                }
            }

            throw RedisException("Incompatible type, nil arrays is not the expect type")
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Unsupported message type: ${message.getType()}")
    }
}

public class ListOfNillableDoubleTupleResponseBuilder <: ResponseBuilder<ArrayList<?GeoCoordinate>> {
    public func build(message: RedisMessage): ArrayList<?GeoCoordinate> {
        if (let Some(message) <- (message as ArraysRedisMessage)) {
            let results = ArrayList<?GeoCoordinate>()
            if (message.isNull() || message.getSize() == 0) {
                return results
            }

            let children = message.getValue()
            if (let Some(children) <- (children as ArraysRedisMessage)) {
                results.add(GeoCoordinateResponseBuilder().build(children))
            } else if (let Some(message) <- (children as NullRedisMessage)) {
                results.add(None)
            } else if (let Some(message) <- (children as BulkStringRedisMessage)) {
                results.add(None)
            }
            return results
        } else if (let Some(message) <- (message as ErrorRedisMessage)) {
            throw RedisException(message.getValue())
        }

        throw RedisException("Unsupported message type: ${message.getType()}")
    }
}
