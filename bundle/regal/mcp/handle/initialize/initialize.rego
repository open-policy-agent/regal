# METADATA
# description: handles the initialize request, which is how the client learns what the server can do
# schemas:
#   - input: schema.regal.mcp.request
package regal.mcp.handle.initialize

import rego.v2

# METADATA
# scope: document
result := {
	"protocolVersion": _version,
	"capabilities": {"tools": {}},
	"serverInfo": {"name": "regal", "version": input.regal.version},
	"instructions": concat(" ", [
		"Regal MCP server.",
		"Use rego_diagnostics, not the regal CLI, to lint Rego files or the whole workspace.",
	]),
}

# The version the client asks for if the server supports it, or else the latest version that it supports.
_version := version if {
	version := input.params.protocolVersion
	version in _supported
} else := _supported[0]

_supported := ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
