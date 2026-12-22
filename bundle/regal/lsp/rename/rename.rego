# METADATA
# description: implementation of the LSP rename feature
# schemas:
#   - input:                schema.regal.lsp.common
#   - input.params:         schema.regal.lsp.textdocumentposition
#   - input.params.newName: {type: "string"}
package regal.lsp.rename

import rego.v2

import data.regal.lsp.util.references

# METADATA
# entrypoint: true
result.response := {"changes": _changes} if {
	_valid_name

	_changes != {}
}

# An invalid name gets an error instead, as a request is answered with either
# a response or an error, never both
result.response := null if {
	_valid_name

	_changes == {}
}

# METADATA
# description: |
#   An invalid new name is reported back to the client as an error, instead of
#   as an empty response that leaves the user without an explanation
# scope: document
result.error := {
	"code": -32602, # invalid params
	"message": sprintf("%q is not a valid identifier", [input.params.newName]),
} if not _identifier

result.error := {
	"code": -32602, # invalid params
	"message": sprintf("%q is reserved in Rego and can't be used as a name", [input.params.newName]),
} if {
	_identifier
	input.params.newName in _reserved
}

_identifier if regex.match(`^[a-zA-Z_][a-zA-Z0-9_]*$`, input.params.newName)

_valid_name if {
	_identifier
	not input.params.newName in _reserved
}

_changes[ref.uri] contains change if {
	some ref in references.refs

	change := {
		"range": ref.range,
		"newText": input.params.newName,
	}
}

_reserved := {
	"_", "as", "contains", "data", "default", "else", "every", "false", "if", "import", "in", "input", "not", "null",
	"package", "some", "true", "with",
}
