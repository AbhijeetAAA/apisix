--
-- Licensed to the Apache Software Foundation (ASF) under one or more
-- contributor license agreements.  See the NOTICE file distributed with
-- this work for additional information regarding copyright ownership.
-- The ASF licenses this file to You under the Apache License, Version 2.0
-- (the "License"); you may not use this file except in compliance with
-- the License.  You may obtain a copy of the License at
--
--     http://www.apache.org/licenses/LICENSE-2.0
--
-- Unless required by applicable law or agreed to in writing, software
-- distributed under the License is distributed on an "AS IS" BASIS,
-- WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
-- See the License for the specific language governing permissions and
-- limitations under the License.
--
local redis_connector = require("resty.redis.connector")
local core            = require("apisix.core")


local _M = {version = 0.1}


local function redis_cli(conf)
    local rc, err = redis_connector.new({
        sentinels         = conf.redis_sentinels,
        master_name       = conf.redis_master_name,
        role              = conf.redis_role or "master",
        username          = conf.redis_username,
        password          = conf.redis_password,
        sentinel_username = conf.sentinel_username,
        sentinel_password = conf.sentinel_password,
        db                = conf.redis_database or 0,
        connect_timeout   = conf.redis_connect_timeout or 1000,
        read_timeout      = conf.redis_read_timeout or 1000,
        keepalive_timeout = conf.redis_keepalive_timeout or 10000,
    })
    if not rc then
        core.log.error("failed to create redis sentinel connector, error: ", err)
        return nil, err
    end

    -- connect() queries the sentinels for the current master and connects to it.
    -- On error it returns "nil, err, previous_errors" where err is the last error
    -- received and previous_errors is a table of the earlier errors.
    local red, err, previous_errors = rc:connect()
    if not red then
        err = "redis sentinel connection failed, err: " .. (err or "unknown error")
        if previous_errors and #previous_errors > 0 then
            err = err .. ", previous_errors: " .. core.table.concat(previous_errors, ", ")
        end
        core.log.error(err)
        return nil, err
    end

    return red, nil
end


function _M.new(conf)
    return redis_cli(conf)
end


return _M
