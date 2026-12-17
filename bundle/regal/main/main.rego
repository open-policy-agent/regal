# METADATA
# description: |
#   the `main` package contains the entrypoints for the linter, and routes
#   requests for linting to linter rules based on the active configuration
#   ---
#   the first step in the linting process is **prepare**, where we perform
#   validation of configuration and parameters, determine capabilities and
#   enabled linter rules, and whatever other tasks we're able to do having
#   only the information available at this stage.
#   ---
#   linter rules either **aggregate** data or **report** violations, where
#   the former is a way to find violations that can't be determined in the
#   scope of a single file
package regal.main

import rego.v2

import data.regal.ast
import data.regal.config
import data.regal.ignored
import data.regal.notices
import data.regal.prepared

# METADATA
# description: |
#   set of all notices returned from linter rules
#   all notices for v1 projects run in the prepare stage, and we only run
#   the (rather expensive per-file notices if a file specifically is not v1
# scope: document
lint.notices contains notice if {
	"lint" in input.regal.operations

	prepared.file_notices

	some category, title
	_rules_to_run[category][title]

	some notice in notices.promoted_notices[category][title]
}

# METADATA
# description: map of all ignore directives encountered when linting
lint.ignore_directives[input.regal.file.name] := ast.ignore_directives if {
	"lint" in input.regal.operations
	ast.ignore_directives != {}
}

# METADATA
# description: all violations from non-aggregate rules
lint.violations := report if {
	not _globally_ignored
	"lint" in input.regal.operations
}

# METADATA
# description: map of all aggregated data from aggregate rules, keyed by filename
lint.aggregates := aggregate if {
	not _globally_ignored
	"collect" in input.regal.operations
}

# METADATA
# description: all violations from aggregate rules
lint.aggregate.violations := aggregate_report if {
	not _globally_ignored
	"aggregate" in input.regal.operations
}

# METADATA
# description: prepared state for linting, after Rego preparation step
lint.prepared := prepared.prepare if "prepare" in input.regal.operations

# METADATA
# title: report
# description: |
#   This is the main entrypoint for linting, The report rule runs all rules against an input AST and produces a report
# entrypoint: true
report contains violation if {
	not is_object(input)

	violation := {
		"category": "error",
		"title": "invalid-input",
		"description": "provided input must be a JSON AST",
	}
}

report contains violation if {
	not input.package

	violation := {
		"category": "error",
		"title": "invalid-input",
		"description": "provided input must be a JSON AST",
	}
}

report contains violation if {
	some violation in _all_violations

	not ignored.by_directive(violation)
}

# Check bundled rules
_all_violations contains violation if {
	some category, title
	_rules_to_run[category][title]

	not prepared.notices[category][title]

	some violation in data.regal.rules[category][title].report
}

# Check custom rules
_all_violations contains violation if {
	some category, title
	violation := data.custom.regal.rules[category][title].report[_]

	not ignored.rule(category, title)
	not ignored.file(category, title, _filename_relative_to_root)
}

default _path_prefix := "/"

_path_prefix := concat("", [config.path_prefix, "/"]) if config.path_prefix != "/"

_filename_relative_to_root := trim_prefix(input.regal.file.name, _path_prefix)

_globally_ignored if {
	some compiled in data.internal.prepared.ignore_patterns.global
	glob.match(compiled, ["/"], _filename_relative_to_root)
}

_rules_to_run[category] contains title if {
	some category, title
	prepared.rules_to_run[category][title]

	not ignored.file(category, title, _filename_relative_to_root)
}
