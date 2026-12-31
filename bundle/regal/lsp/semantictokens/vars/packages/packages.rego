# METADATA
# description: |
#   Helper package for semantic tokens that returns packages
# schemas:
#   - input:        schema.regal.lsp.common
#   - input.params: schema.regal.lsp.textdocument
package regal.lsp.semantictokens.vars.packages

import rego.v2

import data.regal.util

# METADATA
# description: Get the module from workspace
module := data.workspace.parsed[input.params.textDocument.uri]

# METADATA
# description: Package keyword
result contains token if {
	package_location := util.to_location_object(module.package.location)

	token := {
		"line": package_location.row - 1,
		"col": package_location.col - 1,
		"length": package_location.end.col - package_location.col,
		"type": 3,
		"modifiers": 0,
	}
}

# METADATA
# description: Last package path term as token
result contains token if {
	term_loc := util.to_location_object(regal.last(module.package.path).location)

	token := {
		"line": term_loc.row - 1,
		"col": term_loc.col - 1,
		"length": term_loc.end.col - term_loc.col,
		"type": 0,
		"modifiers": 0,
	}
}
