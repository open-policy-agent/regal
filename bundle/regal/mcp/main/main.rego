# METADATA
# description: |
#   Main entrypoint for the MCP server (which is a JSON-RPC server). The input is a request.
#   The response is what is written back to the client, and is undefined for notifications, which
#   have no id and need no response. Requests are routed to the package that handles the method, and only the
#   methods that are not supported are handled here.
# schemas:
#   - input: schema.regal.mcp.request
package regal.mcp.main

import rego.v2

# METADATA
# description: |
#   What the server evaluates for a request. The requirements are provided in `input.regal` before the request is
#   evaluated again for the response, as Rego can't read files.
# entrypoint: true
eval["requirements"] := _requirements

# METADATA
# entrypoint: true
eval["response"] := _response if {
	input.id

	# a handler that has neither a result nor an error has nothing to respond with
	some key in ["result", "error"]
	_response[key]
}

_handler_response := data.regal.mcp.handle[_handler]

_response["jsonrpc"] := "2.0"

_response["id"] := input.id

_response["result"] := _handler_response.result if not _handler_response.error

_response["error"] := _handler_response.error

_response["error"] := _not_found if not _handler

_not_found["code"] := -32601

_not_found["message"] := $"method not found: {input.method}"

_requirements := data.regal.mcp.handle[_handler].requires

_handler := {
	"initialize": "initialize",
	"ping": "ping",
	"tools/list": "tools_list",
	"tools/call": "tools_call",
}[input.method]
