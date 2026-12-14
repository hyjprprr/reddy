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

import redis_sdk.client.api.CommandExecutor

public class GeospatialCommandsImpl <: BaseCommand & GeoCommands {
    public init(commandExecutor: CommandExecutor) {
        super(commandExecutor)
    }

    public func geoadd(key: String, longitude: Float64, latitude: Float64, member: String): Int64 {
        let command = RedisCommandBuilder.geoadd(key, longitude, latitude, member)
        return executeCommand<Int64>(command)
    }

    public func geoadd(key: String, memberCoordinateMap: Map<String, GeoCoordinate>, params: GeoAddParams): Int64 {
        let command = RedisCommandBuilder.geoadd(key, memberCoordinateMap, params)
        return executeCommand<Int64>(command)
    }

    public func geoadd(key: String, memberCoordinateMap: Map<String, GeoCoordinate>): Int64 {
        let command = RedisCommandBuilder.geoadd(key, memberCoordinateMap)
        return executeCommand<Int64>(command)
    }

    public func geodist(key: String, member1: String, member2: String, geoUnit: GeoUnit): ?Float64 {
        let command = RedisCommandBuilder.geodist(key, member1, member2, geoUnit)
        return executeCommand<Float64>(command)
    }

    public func geodist(key: String, member1: String, member2: String): ?Float64 {
        let command = RedisCommandBuilder.geodist(key, member1, member2)
        return executeCommand<Float64>(command)
    }

    public func geohash(key: String, members: Array<String>): ArrayList<?String> {
        let command = RedisCommandBuilder.geohash(key, members)
        return executeCommand<ArrayList<?String>>(command)
    }

    public func geopos(key: String, members: Array<String>): ArrayList<?GeoCoordinate> {
        let command = RedisCommandBuilder.geopos(key, members)
        return executeCommand<ArrayList<?GeoCoordinate>>(command)
    }

    public func georadius(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit,
        params: GeoRadiusParam
    ): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.georadius(key, longitude, latitude, radius, geoUnit, params)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func georadius(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit
    ): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.georadius(key, longitude, latitude, radius, geoUnit)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func georadiusStore(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit,
        store: GeoRadiusStoreParam,
        params: GeoRadiusParam
    ): Int64 {
        let command = RedisCommandBuilder.georadiusStore(
            key,
            longitude,
            latitude,
            radius,
            geoUnit,
            store,
            params
        )
        return executeCommand<Int64>(command)
    }

    public func georadiusStore(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit,
        store: GeoRadiusStoreParam
    ): Int64 {
        let command = RedisCommandBuilder.georadiusStore(
            key,
            longitude,
            latitude,
            radius,
            geoUnit,
            store
        )
        return executeCommand<Int64>(command)
    }

    public func georadiusReadonly(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit,
        params: GeoRadiusParam
    ): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.georadiusReadonly(key, longitude, latitude, radius, geoUnit, params)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func georadiusReadonly(
        key: String,
        longitude: Float64,
        latitude: Float64,
        radius: Float64,
        geoUnit: GeoUnit
    ): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.georadiusReadonly(key, longitude, latitude, radius, geoUnit)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func georadiusByMember(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.georadiusByMember(key, member, radius, unit, params)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func georadiusByMember(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit
    ): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.georadiusByMember(key, member, radius, unit)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func georadiusByMemberStore(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam,
        params: GeoRadiusParam
    ): Int64 {
        let command = RedisCommandBuilder.georadiusByMemberStore(key, member, radius, unit, store, params)
        return executeCommand<Int64>(command)
    }

    public func georadiusByMemberStore(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        store: GeoRadiusStoreParam
    ): Int64 {
        let command = RedisCommandBuilder.georadiusByMemberStore(key, member, radius, unit, store)
        return executeCommand<Int64>(command)
    }

    public func georadiusByMemberReadonly(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit,
        params: GeoRadiusParam
    ): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.georadiusByMemberReadonly(key, member, radius, unit, params)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func georadiusByMemberReadonly(
        key: String,
        member: String,
        radius: Float64,
        unit: GeoUnit
    ): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.georadiusByMemberReadonly(key, member, radius, unit)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func geosearch(key: String, member: String, radius: Float64, unit: GeoUnit): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.geosearch(key, member, radius, unit)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func geosearch(key: String, coord: GeoCoordinate, radius: Float64, unit: GeoUnit): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.geosearch(key, coord, radius, unit)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func geosearch(key: String, member: String, width: Float64, height: Float64, unit: GeoUnit): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.geosearch(key, member, width, height, unit)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func geosearch(key: String, coord: GeoCoordinate, width: Float64, height: Float64, unit: GeoUnit): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.geosearch(key, coord, width, height, unit)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func geosearch(key: String, params: GeoSearchParam): ArrayList<GeoRadiusResponse> {
        let command = RedisCommandBuilder.geosearch(key, params)
        return executeCommand<ArrayList<GeoRadiusResponse>>(command)
    }

    public func geosearchStore(dest: String, src: String, member: String, radius: Float64, unit: GeoUnit): Int64 {
        let command = RedisCommandBuilder.geosearchStore(dest, src, member, radius, unit)
        return executeCommand<Int64>(command)
    }

    public func geosearchStore(dest: String, src: String, coord: GeoCoordinate, radius: Float64, unit: GeoUnit): Int64 {
        let command = RedisCommandBuilder.geosearchStore(dest, src, coord, radius, unit)
        return executeCommand<Int64>(command)
    }

    public func geosearchStore(dest: String, src: String, member: String, width: Float64, height: Float64, unit: GeoUnit): Int64 {
        let command = RedisCommandBuilder.geosearchStore(dest, src, member, width, height, unit)
        return executeCommand<Int64>(command)
    }

    public func geosearchStore(
        dest: String,
        src: String,
        coord: GeoCoordinate,
        width: Float64,
        height: Float64,
        unit: GeoUnit
    ): Int64 {
        let command = RedisCommandBuilder.geosearchStore(dest, src, coord, width, height, unit)
        return executeCommand<Int64>(command)
    }

    public func geosearchStore(dest: String, src: String, params: GeoSearchParam): Int64 {
        let command = RedisCommandBuilder.geosearchStore(dest, src, params)
        return executeCommand<Int64>(command)
    }

    public func geosearchStoreStoreDist(dest: String, src: String, params: GeoSearchParam): Int64 {
        let command = RedisCommandBuilder.geosearchStoreStoreDist(dest, src, params)
        return executeCommand<Int64>(command)
    }
}
