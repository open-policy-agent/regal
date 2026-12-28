# METADATA
# description: the boolean provider suggests `true`/`false` values where appropriate
package regal.lsp.completion.providers.booleans

import rego.v2

import data.regal.lsp.client
import data.regal.lsp.completion.kind
import data.regal.lsp.location

# METADATA
# description: completion suggestions for true/false boolean values
items contains item if {
	line := input.regal.file.lines[input.params.position.line]
	line != ""

	word := location.word_at(line, input.params.position.character + 1)
	word.text != ""

	item := _bool_suggestion(_matched(word), word, client.supports.edit_range_defaults)
}

_bool_str(text) := "true" if startswith("true", text)
_bool_str(text) := "false" if startswith("false", text)

_matched(word) := _bool_str(word.text) if regex.match(`^\s+$`, word.text_before)
_matched(word) := _bool_str(word.text) if strings.any_suffix_match(trim_space(word.text_before), [
	"if",
	",",
	":",
	"(",
	"[",
	"=", # covers =, ==, !=, :=
])

_bool_suggestion(label, _, true) := {
	"label": label,
	"labelDetails": {
		"description": "value",
	},
	"kind": kind.value,
	"detail": "boolean value",
}

_bool_suggestion(label, word, false) := {
	"label": label,
	"labelDetails": {
		"description": "value",
	},
	"kind": kind.value,
	"detail": "boolean value",
	"textEdit": {
		"range": location.word_range(word, input.params.position),
		"newText": label,
	},
}
