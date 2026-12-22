# METADATA
# description: Completion resolver for built-in function documentation
package regal.lsp.completion.resolvers.builtins

import rego.v2

import data.regal.lsp.template

# METADATA
# description: Provides documentation for built-in functions
# schemas:
resolve := json.remove(
	object.union(input.params, {"documentation": {
		"kind": "markdown",
		"value": template.render_for_builtin(data.workspace.builtins[input.params.label]),
	}}),
	["data"],
)
