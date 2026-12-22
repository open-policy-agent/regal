# METADATA
# description: handles the tools/list request, which is how the client learns what tools there are
package regal.mcp.handle.tools_list

import rego.v2

import data.regal.mcp.tool.diagnostics

# METADATA
# description: |
#   the tools, which Claude Code is asked to load up front, so the model does not need a ToolSearch round
result := {"tools": [object.union(diagnostics.definition, {"_meta": {"anthropic/alwaysLoad": true}})]}
