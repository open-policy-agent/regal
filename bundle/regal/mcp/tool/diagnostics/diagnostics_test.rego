package regal.mcp.tool.diagnostics_test

import rego.v2

import data.regal.mcp.tool.diagnostics
import data.regal.result

test_no_violations if {
	diagnostics.result == "No violations."
		with diagnostics.paths as ["a.rego", "b/"]
		with diagnostics._violations as []
}

test_violation_with_docs_link if {
	result := diagnostics.result
		with diagnostics.paths as ["a.rego"]
		with diagnostics._violations as [_violation("a.rego", 3, "opa-fmt")]

	result == concat("\n", [
		"1 violations in a.rego",
		"",
		"a.rego:3:1: style/opa-fmt (error): Something is wrong",
		"",
		"docs: style/opa-fmt https://www.openpolicyagent.org/projects/regal/rules/style/opa-fmt",
	])
}

test_docs_link_is_shown_once_per_rule if {
	result := diagnostics.result
		with diagnostics.paths as ["a.rego"]
		with diagnostics._violations as [
			_violation("a.rego", 3, "opa-fmt"),
			_violation("a.rego", 7, "opa-fmt"),
		]

	result == concat("\n", [
		"2 violations in a.rego",
		"",
		"a.rego:3:1: style/opa-fmt (error): Something is wrong",
		"a.rego:7:1: style/opa-fmt (error): Something is wrong",
		"",
		"docs: style/opa-fmt https://www.openpolicyagent.org/projects/regal/rules/style/opa-fmt",
	])
}

test_violation_without_related_resources if {
	violation := object.remove(_violation("a.rego", 3, "opa-fmt"), {"related_resources"})

	result := diagnostics.result
		with diagnostics.paths as ["a.rego"]
		with diagnostics._violations as [violation]

	result == "1 violations in a.rego\n\na.rego:3:1: style/opa-fmt (error): Something is wrong\n\n"
}

test_violation_without_location if {
	violation := object.remove(_violation("a.rego", 3, "opa-fmt"), {"location", "related_resources"})

	result := diagnostics.result
		with diagnostics.paths as ["a.rego"]
		with diagnostics._violations as [violation]

	result == "1 violations in a.rego\n\nno location: style/opa-fmt (error): Something is wrong\n\n"
}

_violation(file, row, title) := result.fail(_chain(title), {
	"location": {
		"file": file,
		"row": row,
		"col": 1,
	},
})

_chain(title) := [
	{"path": ["regal", "rules", "style", title, "report"]},
	{
		"annotations": {"scope": "package", "description": "Something is wrong"},
		"path": ["regal", "rules", "style", title],
	},
]
