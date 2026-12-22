package regal.mcp.handle.ping_test

import rego.v2

import data.regal.mcp.handle.ping

test_ping_result if ping.result == {}
