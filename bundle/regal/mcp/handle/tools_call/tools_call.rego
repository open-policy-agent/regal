# METADATA
# description: handles the tools/call request, which runs a tool
# schemas:
#   - input: schema.regal.mcp.request
package regal.mcp.handle.tools_call

import rego.v2

import data.regal.mcp.tool.diagnostics

# METADATA
# scope: document
result := {"content": [{"type": "text", "text": input.regal.error}], "isError": true} if {
	input.params.name == diagnostics.definition.name
	input.regal.error
}

result := {"content": [{"type": "text", "text": text}], "isError": false} if {
	input.params.name == diagnostics.definition.name
	not input.regal.error

	text := diagnostics.result
}

# METADATA
# scope: document
error := {"code": -32602, "message": $"unknown tool: {input.params.name}"} if {
	input.params.name != diagnostics.definition.name
}

# METADATA
# scope: document
requires["lint"] := diagnostics.paths if input.params.name == diagnostics.definition.name
