package regal.mcp.handle.tools_list_test

import rego.v2

import data.regal.mcp.handle.tools_list

test_tools_are_loaded_up_front if {
	"rego_diagnostics" in {tool.name | some tool in tools_list.result.tools}

	every tool in tools_list.result.tools {
		tool._meta == {"anthropic/alwaysLoad": true}
	}
}
