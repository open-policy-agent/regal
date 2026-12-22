package regal.mcp.handle.initialize_test

import rego.v2

import data.regal.mcp.handle.initialize

test_initialize_result if {
	result := initialize.result
		with input as _request({"protocolVersion": "2025-06-18"})

	result.protocolVersion == "2025-06-18"
	result.capabilities == {"tools": {}}
	result.serverInfo == {"name": "regal", "version": "v0.0.0"}
	contains(result.instructions, "rego_diagnostics")
}

test_unsupported_version_gets_the_latest_supported if {
	result := initialize.result
		with input as _request({"protocolVersion": "1999-01-01"})

	result.protocolVersion == "2025-11-25"
}

test_missing_version_gets_the_latest_supported if {
	result := initialize.result
		with input as _request({})

	result.protocolVersion == "2025-11-25"
}

_request(params) := {"params": params, "regal": {"version": "v0.0.0"}}
