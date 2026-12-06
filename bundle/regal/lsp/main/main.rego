# METADATA
# description: |
#   Main entrypoint for the parts of the language server implemented in Rego.
#   See the `regal.lsp` package for schemas used for all requests.
package regal.lsp.main

# TBD:
#   - Runtime schema validation of inputs and outputs would be great to
#     do here as we'd leave that out of the handlers

# METADATA
# entrypoint: true
eval := response if {
	handler := _handlers[input.method]
	result := data.regal.lsp[handler].result

	response := object.union(
		{
			# The payload as defined in the language server specification
			"response": result.response,
			# Optional metadata that handlers may want to send back as part
			# of their response. This can be processed either here or in the
			# Go handler later.
			"regal": object.get(result, ["regal"], {}),
		},
		_error(object.get(result, ["error"], null)),
	)
}

# Handlers may set `error` (a `code` and a `message`) to have the request
# answered with an error, as defined in the language server specification,
# instead of with a response.
_error(null) := {}

_error(err) := {"error": err} if err != null

_handlers := {
	"initialize": "initialize",
	"initialized": "initialized",
	"textDocument/codeAction": "codeaction",
	"textDocument/codeLens": "codelens",
	"textDocument/completion": "completion",
	"textDocument/declaration": "declaration",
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
