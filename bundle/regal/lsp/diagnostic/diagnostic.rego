# METADATA
# description: |
#   This is a no-op. Because we accept the textDocument/didChange event, which contains the new content,
#   we don't need to do anything here as once the new content has been parsed, the diagnostics will be sent
#   on the channel regardless of this request.
# related_resources:
#   - https://microsoft.github.io/language-server-protocol/specifications/lsp/3.18/specification/#textDocument_diagnostic
# schemas:
#   - input: schema.regal.lsp.common
package regal.lsp.diagnostic

import rego.v2

# NOTE(anderseknert): I think we should look into actually implementing this. Even if workspace diagnostics see to cover
# all of our needs for the clients we support, I'd prefer it we supported the specification fully and allowed clients
# to decide how to handle diagnostics more freely.

# METADATA
# entrypoint: true
default result["response"] := null
