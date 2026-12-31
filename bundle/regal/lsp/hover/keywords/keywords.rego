# METADATA
# schemas:
#   - input:        schema.regal.lsp.common
#   - input.params: schema.regal.lsp.textdocument
package regal.lsp.hover.keywords

import rego.v2

import data.regal.ast
import data.regal.util

_module := data.workspace.parsed[input.params.textDocument.uri]

# METADATA
# description: collects keywords from input module by the line that they appear on
# scope: document

# METADATA
# description: collects the `if` keyword. this isn't present in the AST, so we'll simply scan the input lines
by_row[row] contains keyword if {
	some i, line in input.regal.file.lines

	col := indexof(line, " if ")
	col > 0

	row := i + 1

	not row in _comment_row_index

	keyword := {
		"name": "if",
		"location": {
			"row": i + 1,
			"col": col + 2,
		},
	}
}

# METADATA
# description: collects the `import` keyword
by_row[loc.row] contains keyword if {
	location := _module.imports[_].location

	loc := util.to_location_object(location)

	keyword := {
		"name": "import",
		"location": {
			"row": loc.row,
			"col": loc.col,
		},
	}
}

# METADATA
# description: collects the `contains` keyword
by_row[loc.row] contains keyword if {
	location := _module.rules[_].head.location

	loc := util.to_location_object(location)
	col := indexof(loc.text, " contains ")

	col > 0

	keyword := {
		"name": "contains",
		"location": {
			"row": loc.row,
			"col": col + 2,
		},
	}
}

# METADATA
# description: collects the `some`, `every` and `in` keywords
by_row[keyword.location.row] contains keyword if {
	walk(_module.rules, [_, value])

	some keyword in _keywords_with_location(value)
}

_keywords_with_location(expr) := keywords if {
	expr.terms.symbols

	[row_str, col_str] := strings.split_n(expr.location, ":", 2)
	location := {
		"row": to_number(row_str),
		"col": to_number(col_str),
	}

	keywords := array.flatten([{"name": "some", "location": location}, _in_on_row(location.row)])
}

_keywords_with_location(expr) := keywords if {
	expr.domain

	[row_str, col_str] := strings.split_n(expr.location, ":", 2)
	location := {
		"row": to_number(row_str),
		"col": to_number(col_str),
	}

	keywords := array.flatten([{"name": "every", "location": location}, _in_on_row(location.row)])
}

_in_on_row(row) := [keyword |
	in_col := indexof(input.regal.file.lines[row - 1], " in ")
	keyword := {
		"name": "in",
		"location": {
			"row": row,
			"col": in_col + 2,
		},
	}
]

_comment_row_index contains location.row if some location in ast.comments_decoded
