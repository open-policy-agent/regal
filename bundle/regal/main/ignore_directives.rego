package regal.main

import rego.v2

import data.regal.ast
import data.regal.config
import data.regal.util

# METADATA
# description: Report unused ignore directives in single file mode
# scope: rule
report contains violation if {
	_rules_to_run.idiomatic["unused-ignore-directive"]
	_is_single_file_mode
	rule_level := config.level_for_rule("idiomatic", "unused-ignore-directive")

	some row, directives in _unused_in_file
	line := input.regal.file.lines[row - 1]
	from := indexof(line, "regal ignore:") + 13
	text := substring(line, from, -1)

	some directive in directives
	not directive in _aggregate_rules # TEMPORARY hard-coded list of aggregate rules until #2238 is resolved

	start_col := (from + indexof(text, directive)) + 1

	violation := object.union(_meta, {
		"description": replace(_meta.description, "{name}", directive),
		"level": rule_level,
		"location": {
			"file": input.regal.file.name,
			"row": row,
			"col": start_col,
			"end": {
				"row": row,
				"col": start_col + count(directive),
			},
			"text": line,
		},
	})
}

# METADATA
# description: collects unused ignore directives in input AST
# scope: rule
aggregate[file]["idiomatic/unused-ignore-directive"][row] contains directive if {
	file := input.regal.file.name

	some row, directives in _unused_in_file
	some directive in directives
}

# METADATA
# description: Report any unused ignore directives in workspace mode
# schemas:
#   - input: schema.regal.aggregate
aggregate_report contains violation if {
	_rules_to_run.idiomatic["unused-ignore-directive"]

	rule_level := config.level_for_rule("idiomatic", "unused-ignore-directive")

	some file, unused in _unused_directives
	some row, directives in unused
	some directive in directives

	not directive in _violations_on_row[file][row]
	not directive in _violations_on_row[file][row + 1]

	line := util.any_set_item(input.aggregates_internal[file].common).lines[row - 1]
	from := indexof(line, "regal ignore:") + 13
	text := substring(line, from, -1)

	col_start := (from + indexof(text, directive)) + 1
	violation := object.union(_meta, {
		"description": replace(_meta.description, "{name}", directive),
		"level": rule_level,
		"location": {
			"file": file,
			"row": row,
			"col": col_start,
			"end": {"row": row, "col": col_start + count(directive)},
			"text": line,
		},
	})
}

_meta := data.regal.rules.idiomatic["unused-ignore-directive"].metadata

_unused_in_file[row] contains directive if {
	file := input.regal.file.name

	some row, directives in ast.ignore_directives
	some directive in directives

	not directive in _violations_on_row[file][row]
	not directive in _violations_on_row[file][row + 1]
}

_unused_directives[file] := unused if {
	some file
	unused := input.aggregates_internal[file]["idiomatic/unused-ignore-directive"]
}

_violations_on_row[violation.location.file][violation.location.row] contains violation.title if {
	"lint" in input.regal.operations
	some violation in _all_violations
}

_violations_on_row[violation.location.file][violation.location.row] contains violation.title if {
	"aggregate" in input.regal.operations
	some violation in _all_aggregate_violations
}

_is_single_file_mode if {
	"lint" in input.regal.operations
	not "collect" in input.regal.operations
}

_aggregate_rules := {
	"unresolved-import",
	"unresolved-reference",
	"impossible-not",
	"missing-metadata",
	"circular-import",
	"no-defined-entrypoint",
}
