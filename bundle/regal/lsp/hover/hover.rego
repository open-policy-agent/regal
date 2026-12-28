# METADATA
# description: |
#   Display tooltips on hover over elements like built-in functions and keywords.
# related_resources:
#   - https://microsoft.github.io/language-server-protocol/specifications/lsp/3.17/specification/#textDocument_hover
# schemas:
#   - input:        schema.regal.lsp.common
#   - input.params: schema.regal.lsp.textdocumentposition
# scope: subpackages
package regal.lsp.hover

import rego.v2

import data.regal.util

import data.regal.lsp.location

import data.regal.lsp.hover.example
import data.regal.lsp.hover.keywords

# METADATA
# entrypoint: true
# scope: document
default result["response"] := null

# METADATA
# description: Return hover information for built-in functions
# scope: rule
result["response"] := hover if {
	line := input.params.position.line
	char := input.params.position.character
	text := input.regal.file.lines[line]
	call := location.ref_at(text, char + 1)

	# ensure this is a call, as e.g. `contains` could refer
	# either to the built-in function or the keyword
	substring(text, char + call.offset_after, 1) == "("

	hover := {
		"contents": {
			"kind": "markdown",
			"value": tooltip(data.workspace.builtins[call.text]),
		},
		"range": {
			"start": {
				"line": line,
				"character": char - call.offset_before,
			},
			"end": {
				"line": line,
				"character": char + call.offset_after,
			},
		},
	}
}

# METADATA
# description: Return hover information for (supported) keywords
# scope: rule
result["response"] := hover if {
	line := input.params.position.line
	char := input.params.position.character
	text := input.regal.file.lines[line]
	word := location.word_at(text, char + 1)

	# cheap check before more expensive AST keywords lookup
	word.text in {"if", "import", "not", "contains", "some", "every", "in"}
	not _contains_call(text, word, char)

	keyword := _keyword(word.text, line + 1, char + 1)

	hover := {
		"contents": {
			"kind": "markdown",
			"value": example.keyword(keyword.name),
		},
		"range": {
			"start": {
				"line": line,
				"character": keyword.location.col - 1,
			},
			"end": {
				"line": line,
				"character": (keyword.location.col - 1) + count(word),
			},
		},
	}
}

_contains_call(text, word, char) if {
	word.text == "contains"
	substring(text, char + word.offset_after, 1) == "("
}

_keyword(name, row, col) := [keyword |
	some keyword in keywords.by_row[row]
	keyword.location.col <= col
	keyword.location.col + count(name) > col
][0]

# METADATA
# description: Render built-in function documentation as a markdown tooltip
tooltip(function) := trim_space($`### [{function.name}]({_doc_url(function)})

{example.builtin(function.name)}{_fenced_rego(function)}

{object.get(function, ["description"], "")}

{_arguments(function)}

{_returns(function)}
`)

default _fenced_rego(_) := ""

_fenced_rego(function) := $"```rego\n{returns} := {function.name}({fn_args})\n```" if {
	function.name != "print"

	returns := object.get(function, ["decl", "result", "name"], "output")
	fn_args := concat(", ", [arg.name | some arg in function.decl.args])
}

_fenced_rego(function) := $"```rego\n{function.name}(arg1, arg2, ...)\n```\n" if function.decl.variadic

_category(function) := function.categories[0] if {
	function.categories != []
} else := util.substring_to(function.name, 0, ".")

_doc_url(function) := override if {
	override := _doc_override(function)
} else := $"https://www.openpolicyagent.org/docs/policy-reference/#builtin-{category}-{buf_name}" if {
	category := _category(function)
	buf_name := replace(function.name, ".", "")
}

_doc_override(function) := "https://www.openpolicyagent.org/docs/policy-reference/builtins/opa#debugging" if {
	# annoying special case that we should fix in OPA
	# (there's no anchor for the print function)
	function.name == "print"
}

_doc_override(function) := substring(text, 4, 1000) if {
	# first see if there's an explicit link override in the categories
	# which is a hack EOPA did/does for custom links since 1.29.1
	some text in function.categories

	startswith(text, "url=")
}

default _arguments(_) := ""

# regal ignore:narrow-argument
_arguments(function) := text if {
	function.decl.args != []

	args := [$"- `{arg.name}` {arg.type} - {arg.description}" | some arg in function.decl.args]
	text := concat("\n", array.flatten(["#### Arguments\n", args]))
}

default _returns(_) := ""

_returns(function) := $"#### Returns `{name}` of type `{function.decl.result.type}`: {description}\n" if {
	name := object.get(function, ["decl", "result", "name"], "output")
	description := object.get(function, ["decl", "result", "description"], "")
}
