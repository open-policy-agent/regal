package regal.rules.testing["asserting-nothing_test"]

import rego.v2

import data.regal.ast
import data.regal.config

import data.regal.rules.testing["asserting-nothing"] as rule

test_fail_parametrized_test_asserting_nothing if {
	module := regal.parse_module("foo_test.rego", `
	package foo_test

	test_params[name] if {
		some upper in ["FOO", "BAR", "BAZ"]
		name := lower(upper)
	}
	`)

	r := rule.report
		with input as module
		with config.capabilities as _capabilities

	r == {{
		"category": "testing",
		"description": "Test asserts nothing",
		"related_resources": [{
			"description": "documentation",
			"ref": "https://www.openpolicyagent.org/projects/regal/rules/testing/asserting-nothing",
		}],
		"title": "asserting-nothing",
		"location": {
			"col": 2,
			"file": "foo_test.rego",
			"row": 4,
			"end": {
				"col": 19,
				"row": 4,
			},
			"text": "\ttest_params[name] if {",
		},
		"level": "error",
	}}
}

test_fail_explicit_true_head if {
	r := rule.report
		with input as ast.policy("test_x := true if { x := 1 }")
		with config.capabilities as _capabilities

	_rows(r) == {3}
}

test_fail_destructuring_and_some_key_value if {
	r := rule.report
		with input as ast.policy(`test_x if {
			[a, b] := [1, 2]
			some k, v in {"a": 1}
			c := [a, b, k, v]
		}`)
		with config.capabilities as _capabilities

	_rows(r) == {3}
}

test_fail_wildcard_index if {
	r := rule.report
		with input as ast.policy("test_x if { x := [1, 2][_] }")
		with config.capabilities as _capabilities

	_rows(r) == {3}
}

test_fail_array_starting_with_local_ref if {
	r := rule.report
		with input as ast.policy(`test_x if { obj := {"id": 1}; ids := [obj.id] }`)
		with config.capabilities as _capabilities

	_rows(r) == {3}
}

test_success_comparison_is_an_assertion if {
	r := rule.report
		with input as ast.policy("test_x if { x := 1; x == 1 }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_data_reference if {
	r := rule.report
		with input as ast.policy("test_x if { x := data.p.allow }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_input_reference if {
	r := rule.report
		with input as ast.policy("test_x if { x := input.foo }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_package_rule_reference if {
	r := rule.report
		with input as ast.policy("allow := true\n\ntest_x if { x := allow }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_user_function_call if {
	r := rule.report
		with input as ast.policy("f(x) := x\n\ntest_x if { y := f(1) }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_head_value_not_true if {
	r := rule.report
		with input as ast.policy("test_x := false if { x := 1 }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_print_is_an_assertion if {
	r := rule.report
		with input as ast.policy("test_x if { x := 1; print(x) }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_no_body if {
	r := rule.report
		with input as ast.policy("test_x := true")
		with config.capabilities as _capabilities

	r == set()
}

test_success_else_branch if {
	r := rule.report
		with input as ast.policy("test_x if { x := 1 } else := false")
		with config.capabilities as _capabilities

	r == set()
}

test_success_not_a_test if {
	r := rule.report
		with input as ast.policy("allow if { x := 1 }\n\ntodo_test_x if { x := 1 }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_collection_is_not_declared if {
	r := rule.report
		with input as ast.policy("test_x if { some x in data.foo }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_key_value_collection_is_not_declared if {
	r := rule.report
		with input as ast.policy("test_x if { some k, v in input.foo }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_import_named_like_builtin_namespace if {
	r := rule.report
		with input as ast.policy("import data.lib.time\n\ntest_x if { ns := time.parse_rfc3339_ns(\"x\") }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_function_named_like_builtin if {
	r := rule.report
		with input as ast.policy("lower(s) := s if s == \"x\"\n\ntest_x if { v := lower(\"y\") }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_function_named_like_namespaced_builtin if {
	r := rule.report
		with input as ast.policy(`
			time.parse_rfc3339_ns(s) := 1 if s == "x"

			test_x if { v := time.parse_rfc3339_ns("y") }
		`)
		with config.capabilities as _capabilities

	r == set()
}

test_success_call_to_function_of_other_package if {
	r := rule.report
		with input as ast.policy("test_x if { v := data.lib.f(1) }")
		with config.capabilities as _capabilities

	r == set()
}

test_success_call_to_unknown_function_in_builtin_namespace if {
	r := rule.report
		with input as ast.policy("test_x if { v := time.other(1) }")
		with config.capabilities as _capabilities

	r == set()
}

_capabilities := {"builtins": {
	"assign": {},
	"equal": {},
	"internal.member_2": {},
	"internal.member_3": {},
	"lower": {},
	"print": {},
	"time.parse_rfc3339_ns": {},
}}

_rows(report) := {violation.location.row | some violation in report}
