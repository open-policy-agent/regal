package regal.mcp.main_test

import rego.v2

import data.regal.mcp.main

test_request_is_routed_to_the_handler if {
	response := main.eval.response
		with input as _request("ping")

	response.result == {}
}

test_error_from_the_handler_is_the_response if {
	response := main.eval.response
		with input as object.union(_request("tools/call"), {"params": {"name": "nope"}})

	response.error.code == -32602
}

test_unsupported_method_is_an_error if {
	response := main.eval.response
		with input as _request("nope")

	response.error.code == -32601
	response.error.message == "method not found: nope"
}

test_notification_has_no_response if {
	not main.eval.response
		with input as {"jsonrpc": "2.0", "method": "notifications/initialized"}
}

test_requirements_are_from_the_handler if {
	request := object.union(_request("tools/call"), {"params": {"name": "rego_diagnostics"}})

	main.eval.requirements == {"lint": ["/workspace"]}
		with input as request
}

_request(method) := {
	"jsonrpc": "2.0",
	"id": 1,
	"method": method,
	"regal": {"version": "v0.0.0", "environment": {"workspace_root_path": "/workspace"}},
}
