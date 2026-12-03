package regal.mcp.handle.tools_call_test

import rego.v2

import data.regal.mcp.handle.tools_call
import data.regal.mcp.tool.diagnostics

test_result_is_the_text_of_the_tool if {
	result := tools_call.result
		with input as _request({"files": ["a.rego"]})
		with diagnostics.result as "No violations."

	result == {"content": [{"type": "text", "text": "No violations."}], "isError": false}
}

test_failure_of_the_tool_is_a_result_the_model_can_see if {
	request := object.union(_request({"files": ["nope.rego"]}), {"regal": {"error": "no such file"}})

	result := tools_call.result
		with input as request

	result == {"content": [{"type": "text", "text": "no such file"}], "isError": true}
}

test_the_paths_are_linted_by_the_server if {
	tools_call.requires == {"lint": ["a.rego"]}
		with input as _request({"files": ["a.rego"]})
}

test_the_workspace_is_linted_by_default if {
	tools_call.requires == {"lint": ["/workspace"]}
		with input as _request({})
}

test_unknown_tool_is_an_error if {
	error := tools_call.error
		with input as {"params": {"name": "nope"}}

	error == {"code": -32602, "message": "unknown tool: nope"}
}

test_no_result_for_unknown_tool if not tools_call.result
	with input as {"params": {"name": "nope"}}

_request(arguments) := {
	"params": {
		"name": "rego_diagnostics",
		"arguments": arguments,
	},
	"regal": {
		"environment": {
			"workspace_root_path": "/workspace",
		},
		"violations": [],
	},
}
