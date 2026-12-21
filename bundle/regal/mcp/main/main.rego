# METADATA
# description: |
#   Main entrypoint for the MCP server (which is a JSON-RPC server). The input is a request.
#   The response is what is written back to the client, and is undefined for notifications, which
#   have no id and need no response. Requests are routed to the package that handles the method, and only the
#   methods that are not supported are handled here.
# schemas:
#   - input: schema.regal.mcp.request
package regal.mcp.main

# METADATA
# description: |
#   What the server evaluates for a request. The requirements are provided in `input.regal` before the request is
#   evaluated again for the response, as Rego can't read files.
# entrypoint: true
eval["requirements"] := _requirements

# METADATA
# entrypoint: true
eval["response"] := _response

_response := {"jsonrpc": "2.0", "id": input.id, "result": data.regal.mcp.handle[_handler].result} if input.id

_response := {"jsonrpc": "2.0", "id": input.id, "error": data.regal.mcp.handle[_handler].error} if input.id

_response := {
	"jsonrpc": "2.0",
	"id": input.id,
	"error": {"code": -32601, "message": $"method not found: {input.method}"},
} if {
	input.id
	not _handler
}

_requirements := data.regal.mcp.handle[_handler].requires

_handler := {
	"initialize": "initialize",
	"ping": "ping",
	"tools/list": "tools_list",
	"tools/call": "tools_call",
}[input.method]
