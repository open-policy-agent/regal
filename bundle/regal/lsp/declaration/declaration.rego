# METADATA
# description: |
#   Declaration handler points to the location where the variable at the pointer was declared
#   (e.g. var in `some var` or `var := 1`), if such a declaration exists.
# related_resources:
#   - https://microsoft.github.io/language-server-protocol/specifications/lsp/3.18/specification/#textDocument_declaration
# schemas:
#   - input:        schema.regal.lsp.common
#   - input.params: schema.regal.lsp.textdocumentposition
package regal.lsp.declaration

import rego.v2

import data.regal.lsp.client
import data.regal.lsp.util.find
import data.regal.lsp.util.range

# METADATA
# entrypoint: true
default result["response"] := null

result["response"] := symbol_location

# METADATA
# description: |
#   Returns the locationLink of the symbol declaration if it exists
#   and the client supports that format.
symbol_location := location_link if {
	client.capabilities.textDocument.declaration.linkSupport == true

	[rule_range, decl_range] := _rule_and_decl_ranges

	location_link := [{
		"targetUri": input.params.textDocument.uri,
		"targetRange": rule_range,
		"targetSelectionRange": decl_range,
	}]
}

# METADATA
# description: |
#   Returns the location of the symbol declaration if link support is not available.
symbol_location := location if {
	not client.capabilities.textDocument.declaration.linkSupport

	location := {
		"uri": input.params.textDocument.uri,
		"range": _rule_and_decl_ranges[1],
	}
}

_rule_and_decl_ranges := [range.parse(rule.location), range.parse(decl.location)] if {
	[decl, rule_index] := find.declaration_at_position

	rule := data.workspace.parsed[input.params.textDocument.uri].rules[rule_index]
}

_link_support := client.capabilities.textDocument.declaration.linkSupport
