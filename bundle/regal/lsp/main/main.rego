# METADATA
# description: |
#   Main entrypoint for the parts of the language server implemented in Rego.
#   See the `regal.lsp` package for schemas used for all requests.
package regal.lsp.main

import rego.v2

# TBD:
#   - Runtime schema validation of inputs and outputs would be great to
#     do here as we'd leave that out of the handlers

# METADATA
# entrypoint: true
# description: |
#   The result of the handler for the method. That is an object holding either
#   the `response` (the payload as defined in the language server specification)
#   or an `error` (a `code` and a `message`), never both, plus optional `regal`
#   metadata to be processed by the Go handler.
eval := data.regal.lsp[handler].result if handler := _handlers[input.method]

_handlers := {
	"initialize": "initialize",
	"initialized": "initialized",
	"textDocument/codeAction": "codeaction",
	"textDocument/codeLens": "codelens",
	"textDocument/completion": "completion",
	"textDocument/declaration": "declaration",
	"textDocument/definition": "definition",
	"textDocument/diagnostic": "diagnostic",
	"textDocument/documentLink": "documentlink",
	"textDocument/documentHighlight": "documenthighlight",
	"textDocument/documentSymbol": "documentsymbol",
	"textDocument/foldingRange": "foldingrange",
	"textDocument/hover": "hover",
	"textDocument/inlayHint": "inlayhint",
	"textDocument/linkedEditingRange": "linkededitingrange",
	"textDocument/prepareRename": "preparerename",
	"textDocument/references": "references",
	"textDocument/rename": "rename",
	"textDocument/selectionRange": "selectionrange",
	"textDocument/signatureHelp": "signaturehelp",
	"workspace/symbol": "workspacesymbol",
	"completionItem/resolve": "completion",
	"inlayHint/resolve": "inlayhint_resolve",
	"textDocument/semanticTokens/full": "semantictokens",
}
