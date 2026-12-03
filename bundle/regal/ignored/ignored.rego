# METADATA
# description: Package ignored contains rules and helpers for determining ignored files and rules.
package regal.ignored

import rego.v2

import data.regal.ast
import data.regal.config

# METADATA
# description: |
#   determines if file should be ignored, either because of an override,
#   or because the specific rule configuration excludes it
#
#   imitates .gitignore pattern matching as best it can
#   ref: https://git-scm.com/docs/gitignore#_pattern_format
file(category, title, file) if {
	some compiled in data.internal.prepared.ignore_patterns.files[category][title]
	glob.match(compiled, ["/"], file)
}

# METADATA
# description: determines if a rule is ignored based configuration and overrides
rule(category, title) if config.ignored_rule(category, title)

# METADATA
# description: |
#   determines if a violation is ignored by a directive located
#   either on the same row as the violation or the row above it
by_directive(violation) if {
	violation.title in ast.ignore_directives[violation.location.row]
} or {
	violation.title in ast.ignore_directives[violation.location.row - 1]
}
