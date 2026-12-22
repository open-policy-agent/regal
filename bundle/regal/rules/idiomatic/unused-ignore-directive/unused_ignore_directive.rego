# METADATA
# description: Ignore directive "{name}" matches no violation
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/idiomatic/unused-ignore-directive
package regal.rules.idiomatic["unused-ignore-directive"]

import rego.v2

# NOTE: This is a special case as we can't determine unused directives without having
# actually first evaluated all the input files against both the configured rules and
# any directives found. The logic for this can't reside anywhere else but in the main
# evaluation loop, and this package acts merely as a placeholder for the purpose of
# documentation.

# METADATA
# description: |
#   Metadata for rule, retrieved from main logic on encountered violations and
#   returned in the same format as the violation object
metadata := formatted if {
	some entry in rego.metadata.chain()
	entry.annotations.scope == "package"

	[_, _, category, title] := entry.path

	formatted := object.union(object.remove(entry.annotations, {"scope"}), {
		"category": category,
		"title": title,
	})
}
