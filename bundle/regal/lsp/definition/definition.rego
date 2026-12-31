# METADATA
# description: implementation of the LSP Go to Definition Request, textDocument/definition
# related_resources:
#   - https://microsoft.github.io/language-server-protocol/specifications/lsp/3.17/specification/#textDocument_definition
# schemas:
#   - input:        schema.regal.lsp.common
#   - input.params: schema.regal.lsp.textdocumentposition
package regal.lsp.definition

import rego.v2

import data.regal.lsp.util.references

# METADATA
# entrypoint: true
default result["response"] := null

# the first definition, as there can be many, like the heads of a rule in different files. Those in the current file
# come first. The smallest key of file and position wins, and the last item of the key is the definition itself.
result["response"] := regal.last(min([[
	definition.uri != input.params.textDocument.uri,
	definition.uri,
	definition.range.start.line,
	definition.range.start.character,
	definition,
] |
	some definition in references.definitions
]))
