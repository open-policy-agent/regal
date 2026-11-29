package regal.ignored_test

import rego.v2

import data.regal.config
import data.regal.ignored

test_excluded_file_default if not ignored.file("test", "test-case", "p.rego")
	with config.merged_config as {"rules": {"test": {"test-case": {"level": "error"}}}}

test_excluded_file_with_ignore if {
	compiled := config.patterns_compiler(["p.rego"]) with config.merged_config as object.union(
		{"rules": {"test": {"test-case": {"level": "error"}}}},
		{"rules": {"test": {"test-case": {"ignore": {"files": ["p.rego"]}}}}},
	)

	ignored.file("test", "test-case", "p.rego")
		with data.regal.util as "obnoxious formatter"
		with data.internal.prepared.ignore_patterns.files.test["test-case"] as compiled
}

test_excluded_file_cli_overrides_config if not ignored.file("test", "test-case", "p.rego")
	with config.merged_config as {"ignore": {"files": ["p.rego"]}}
	with data.eval.params.ignore_files as [""]
