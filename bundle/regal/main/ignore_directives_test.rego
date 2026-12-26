package regal.main_test

import rego.v2

import data.regal.ast
import data.regal.main
import data.regal.util

test_ignore_directive_single_file_mode[$"{directives}: {rule}"] if {
	some [directives, rule, want_unused] in [
		["prefer-snake-case", "foobar := 1", {"prefer-snake-case"}],
		["prefer-snake-case", "foo.Bar := 1", set()],
		["prefer-snake-case,metasyntactic-variable", "foo.Bar := 1", set()],
		["prefer-snake-case,unknown-rule", "foo.Bar := 1", {"unknown-rule"}],
		["prefer-snake-case,unknown-rule,metasyntactic-variable", "foo.Bar := 1", {"unknown-rule"}],
		["prefer-snake-case,unknown-rule", "foobar := 1", {"unknown-rule", "prefer-snake-case"}],
		["unknown-rule,prefer-snake-case", "foobar := 1", {"unknown-rule", "prefer-snake-case"}],
		[" prefer-snake-case,   unknown-spaces ", "foobar := 1", {"unknown-spaces", "prefer-snake-case"}],
		["prefer-snake-case # comment", "foobar := 1", {"prefer-snake-case"}],
	]

	report := main.report
		with input as ast.policy($"# regal ignore: {directives}\n{rule}")
		with data.regal.prepared.rules_to_run as {
			"idiomatic": {"unused-ignore-directive"},
			"style": {"prefer-snake-case"},
			"testing": {"metasyntactic-variable"},
		}

	_found_unused(report) == want_unused
}

test_ignore_directive_single_file_mode_warning if {
	module := ast.policy("# regal ignore: prefer-snake-case\nfoobar := 1")
	report := main.report
		with input as module
		with data.regal.config.rules as {"idiomatic": {"unused-ignore-directive": {"level": "warning"}}}
		with data.regal.prepared.rules_to_run as {
			"idiomatic": {"unused-ignore-directive"},
			"style": {"prefer-snake-case"},
		}

	violation := util.single_set_item(report)
	violation.level == "warning"

	_found_unused(report) == {"prefer-snake-case"}
}

test_ignore_directive_single_file_mode_rule_ignored if {
	module := ast.policy("# regal ignore: prefer-snake-case\nfoobar := 1")
	report := main.report
		with input as module
		with data.regal.prepared.rules_to_run as {
			"style": {"prefer-snake-case"},
		}

	count(report) == 0
}

test_ignore_directive_single_file_mode_aggregate_rule if {
	report := main.report
		with input as ast.policy("# regal ignore: unresolved-import,prefer-snake-case\nimport data.unresolved")
		with data.internal.aggregate_rules as {"unresolved-import"}
		with data.regal.prepared.rules_to_run as {
			"idiomatic": {"unused-ignore-directive"},
			"imports": {"unresolved-import"},
			"style": {"prefer-snake-case"},
		}

	_found_unused(report) == {"prefer-snake-case"}
}

test_ignore_directive_workspace_mode if {
	rules_to_run := {
		"idiomatic": {"unused-ignore-directive"},
		"imports": {"unresolved-reference"},
		"style": {"prefer-snake-case"},
	}
	aggregates_internal := object.union_n([aggregate |
		some file, policy in {
			"a.rego": "package a\nrule := 1",
			"b.rego": "package b\n# regal ignore: unresolved-reference\nrule := data.a.rule", # unused
			"c.rego": "package c\n# regal ignore: unresolved-reference\nrule := data.b.unresolved", # used
		}
		aggregate := main.aggregate
			with input as regal.parse_module(file, policy)
			with input.regal.operations as {"lint", "collect"}
			with data.regal.prepared.aggregate_keys as {
				"idiomatic": {"unused-ignore-directive": "idiomatic/unused-ignore-directive"},
				"imports": {"unresolved-reference": "imports/unresolved-reference"},
				"style": {"prefer-snake-case": "style/prefer-snake-case"},
			}
			with data.regal.prepared.rules_to_run as rules_to_run
	])

	report := main.aggregate_report
		with input.aggregates_internal as aggregates_internal
		with input.regal.operations as {"aggregate"}
		with data.regal.prepared.rules_to_run as rules_to_run

	violation := util.single_set_item(report)
	violation.title == "unused-ignore-directive"
	violation.level == "error"

	_found_unused(report) == {"unresolved-reference"}
}

_found_unused(report) := {name |
	some violation in report
	violation.title == "unused-ignore-directive"
	name := trim_suffix(trim_prefix(violation.description, `Ignore directive "`), `" matches no violation`)
}
