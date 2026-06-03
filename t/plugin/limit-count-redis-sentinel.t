#
# Licensed to the Apache Software Foundation (ASF) under one or more
# contributor license agreements.  See the NOTICE file distributed with
# this work for additional information regarding copyright ownership.
# The ASF licenses this file to You under the Apache License, Version 2.0
# (the "License"); you may not use this file except in compliance with
# the License.  You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#

BEGIN {
    if ($ENV{TEST_NGINX_CHECK_LEAK}) {
        $SkipReason = "unavailable for the hup tests";

    } else {
        $ENV{TEST_NGINX_USE_HUP} = 1;
        undef $ENV{TEST_NGINX_USE_STAP};
    }
}

use t::APISIX 'no_plan';

repeat_each(1);
no_long_string();
no_shuffle();
no_root_location();

add_block_preprocessor(sub {
    my ($block) = @_;

    if (!$block->request) {
        $block->set_value("request", "GET /t");
    }

    if (!$block->error_log && !$block->no_error_log) {
        $block->set_value("no_error_log", "[error]\n[alert]");
    }
});

run_tests;

__DATA__

=== TEST 1: set route without redis_master_name (required)
--- config
    location /t {
        content_by_lua_block {
            local t = require("lib.test_admin").test
            local code, body = t('/apisix/admin/routes/1',
                ngx.HTTP_PUT,
                [[{
                    "uri": "/hello",
                    "plugins": {
                        "limit-count": {
                            "count": 2,
                            "time_window": 2,
                            "rejected_code": 503,
                            "key": "remote_addr",
                            "policy": "redis-sentinel",
                            "redis_sentinels": [
                                 {"host": "127.0.0.1", "port": 26379}
                             ],
                             "redis_role": "master"
                        }
                    },
                    "upstream": {
                        "nodes": {
                            "127.0.0.1:1980": 1
                        },
                        "type": "roundrobin"
                    }
                }]]
                )

            if code >= 300 then
                ngx.status = code
            end
            ngx.say(body)
        }
    }
--- error_code: 400



=== TEST 2: set route without redis_sentinels (required)
--- config
    location /t {
        content_by_lua_block {
            local t = require("lib.test_admin").test
            local code, body = t('/apisix/admin/routes/1',
                ngx.HTTP_PUT,
                [[{
                    "uri": "/hello",
                    "plugins": {
                        "limit-count": {
                            "count": 2,
                            "time_window": 2,
                            "rejected_code": 503,
                            "key": "remote_addr",
                            "policy": "redis-sentinel",
                            "redis_role": "master",
                            "redis_master_name": "mymaster"
                        }
                    },
                    "upstream": {
                        "nodes": {
                            "127.0.0.1:1980": 1
                        },
                        "type": "roundrobin"
                    }
                }]]
                )

            if code >= 300 then
                ngx.status = code
            end
            ngx.say(body)
        }
    }
--- error_code: 400



=== TEST 3: set route with redis sentinel
--- config
    location /t {
        content_by_lua_block {
            local t = require("lib.test_admin").test
            local code, body = t('/apisix/admin/routes/1',
                ngx.HTTP_PUT,
                [[{
                    "uri": "/hello",
                    "plugins": {
                        "limit-count": {
                            "count": 2,
                            "time_window": 2,
                            "rejected_code": 503,
                            "key": "remote_addr",
                            "policy": "redis-sentinel",
                            "redis_sentinels": [
                                {"host": "127.0.0.1", "port": 26379}
                            ],
                            "redis_username": "master",
                            "redis_password": "master-password",
                            "redis_master_name": "mymaster",
                            "redis_role": "master"
                        }
                    },
                    "upstream": {
                        "nodes": {
                            "127.0.0.1:1980": 1
                        },
                        "type": "roundrobin"
                    }
                }]]
                )

            if code >= 300 then
                ngx.status = code
            end
            ngx.say(body)
        }
    }
--- response_body
passed



=== TEST 4: up the limit
--- pipelined_requests eval
["GET /hello", "GET /hello", "GET /hello", "GET /hello"]
--- error_code eval
[200, 200, 503, 503]



=== TEST 5: set route with a different limit count (redis_database 1)
--- config
    location /t {
        content_by_lua_block {
            local t = require("lib.test_admin").test
            local code, body = t('/apisix/admin/routes/1',
                ngx.HTTP_PUT,
                [[{
                    "uri": "/hello",
                    "plugins": {
                        "limit-count": {
                            "count": 2,
                            "time_window": 2,
                            "rejected_code": 503,
                            "key": "remote_addr",
                            "policy": "redis-sentinel",
                            "redis_sentinels": [
                                 {"host": "127.0.0.1", "port": 26379}
                             ],
                             "redis_master_name": "mymaster",
                             "redis_role": "master",
                             "redis_database": 1
                        }
                    },
                    "upstream": {
                        "nodes": {
                            "127.0.0.1:1980": 1
                        },
                        "type": "roundrobin"
                    }
                }]]
                )

            if code >= 300 then
                ngx.status = code
            end
            local code, body = t('/apisix/admin/routes/2',
                ngx.HTTP_PUT,
                [[{
                    "uri": "/hello1",
                    "plugins": {
                        "limit-count": {
                            "count": 1,
                            "time_window": 2,
                            "rejected_code": 503,
                            "key": "remote_addr",
                            "policy": "redis-sentinel",
                            "redis_sentinels": [
                                 {"host": "127.0.0.1", "port": 26379}
                             ],
                             "redis_master_name": "mymaster",
                             "redis_role": "master",
                             "redis_database": 1
                        }
                    },
                    "upstream": {
                        "nodes": {
                            "127.0.0.1:1980": 1
                        },
                        "type": "roundrobin"
                    }
                }]]
                )

            if code >= 300 then
                ngx.status = code
            end
            ngx.say(body)
        }
    }
--- response_body
passed



=== TEST 6: up the limit
--- pipelined_requests eval
["GET /hello", "GET /hello", "GET /hello", "GET /hello1", "GET /hello1"]
--- error_code eval
[200, 200, 503, 200, 503]



=== TEST 7: set route pointing at an ACL-protected sentinel, without sentinel credentials
--- config
    location /t {
        content_by_lua_block {
            local t = require("lib.test_admin").test
            local code, body = t('/apisix/admin/routes/1',
                ngx.HTTP_PUT,
                [[{
                    "uri": "/hello",
                    "plugins": {
                        "limit-count": {
                            "count": 2,
                            "time_window": 2,
                            "rejected_code": 503,
                            "key": "remote_addr",
                            "policy": "redis-sentinel",
                            "redis_sentinels": [
                                 {"host": "127.0.0.1", "port": 26380}
                             ],
                             "redis_master_name": "mymaster",
                             "redis_role": "master",
                             "redis_database": 1
                        }
                    },
                    "upstream": {
                        "nodes": {
                            "127.0.0.1:1980": 1
                        },
                        "type": "roundrobin"
                    }
                }]]
                )
            if code >= 300 then
                ngx.status = code
            end
            ngx.say(body)
        }
    }
--- response_body
passed



=== TEST 8: request fails because the sentinel needs authentication
--- request
GET /hello
--- error_code: 500
--- error_log
NOAUTH Authentication required



=== TEST 9: set route with authenticated redis sentinel (sentinel_username/password)
--- config
    location /t {
        content_by_lua_block {
            local t = require("lib.test_admin").test
            local code, body = t('/apisix/admin/routes/1',
                ngx.HTTP_PUT,
                [[{
                    "uri": "/hello",
                    "plugins": {
                        "limit-count": {
                            "count": 2,
                            "time_window": 2,
                            "rejected_code": 503,
                            "key": "remote_addr",
                            "policy": "redis-sentinel",
                            "redis_sentinels": [
                                 {"host": "127.0.0.1", "port": 26380}
                             ],
                             "redis_master_name": "mymaster",
                             "redis_role": "master",
                             "redis_database": 1,
                             "sentinel_username": "admin",
                             "sentinel_password": "admin-password"
                        }
                    },
                    "upstream": {
                        "nodes": {
                            "127.0.0.1:1980": 1
                        },
                        "type": "roundrobin"
                    }
                }]]
                )

            if code >= 300 then
                ngx.status = code
            end
            local code, body = t('/apisix/admin/routes/2',
                ngx.HTTP_PUT,
                [[{
                    "uri": "/hello1",
                    "plugins": {
                        "limit-count": {
                            "count": 1,
                            "time_window": 2,
                            "rejected_code": 503,
                            "key": "remote_addr",
                            "policy": "redis-sentinel",
                            "redis_sentinels": [
                                 {"host": "127.0.0.1", "port": 26380}
                             ],
                             "redis_master_name": "mymaster",
                             "redis_role": "master",
                             "redis_database": 1,
                             "sentinel_username": "admin",
                             "sentinel_password": "admin-password"
                        }
                    },
                    "upstream": {
                        "nodes": {
                            "127.0.0.1:1980": 1
                        },
                        "type": "roundrobin"
                    }
                }]]
                )

            if code >= 300 then
                ngx.status = code
            end
            ngx.say(body)
        }
    }
--- response_body
passed



=== TEST 10: up the limit
--- pipelined_requests eval
["GET /hello", "GET /hello", "GET /hello", "GET /hello1", "GET /hello1"]
--- error_code eval
[200, 200, 503, 200, 503]



=== TEST 11: set route with unreachable redis sentinels
--- config
    location /t {
        content_by_lua_block {
            local t = require("lib.test_admin").test
            local code, body = t('/apisix/admin/routes/1',
                ngx.HTTP_PUT,
                [[{
                    "uri": "/hello",
                    "plugins": {
                        "limit-count": {
                            "count": 2,
                            "time_window": 2,
                            "rejected_code": 503,
                            "key": "remote_addr",
                            "policy": "redis-sentinel",
                            "redis_sentinels": [
                                 {"host": "127.0.0.1", "port": 503},
                                 {"host": "127.0.0.2", "port": 503}
                             ],
                             "redis_master_name": "mymaster",
                             "redis_role": "master"
                        }
                    },
                    "upstream": {
                        "nodes": {
                            "127.0.0.1:1980": 1
                        },
                        "type": "roundrobin"
                    }
                }]]
                )

            if code >= 300 then
                ngx.status = code
            end
            ngx.say(body)
        }
    }
--- response_body
passed



=== TEST 12: request fails because no sentinel is reachable
--- request
GET /hello
--- error_code: 500
--- error_log
no hosts available



=== TEST 13: set route with invalid redis username/password
--- config
    location /t {
        content_by_lua_block {
            local t = require("lib.test_admin").test
            local code, body = t('/apisix/admin/routes/1',
                ngx.HTTP_PUT,
                [[{
                    "uri": "/hello",
                    "plugins": {
                        "limit-count": {
                            "count": 2,
                            "time_window": 2,
                            "rejected_code": 503,
                            "key": "remote_addr",
                            "policy": "redis-sentinel",
                            "redis_sentinels": [
                                {"host": "127.0.0.1", "port": 26379}
                            ],
                            "redis_username": "invalid",
                            "redis_password": "invalid",
                            "redis_master_name": "mymaster",
                            "redis_role": "master"
                        }
                    },
                    "upstream": {
                        "nodes": {
                            "127.0.0.1:1980": 1
                        },
                        "type": "roundrobin"
                    }
                }]]
                )

            if code >= 300 then
                ngx.status = code
            end
            ngx.say(body)
        }
    }
--- response_body
passed



=== TEST 14: request fails because the master credentials are invalid
--- request
GET /hello
--- error_code: 500
--- error_log
invalid username-password pair
