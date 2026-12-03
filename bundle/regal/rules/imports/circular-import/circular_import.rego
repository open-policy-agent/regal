# METADATA
# description: Circular import
# related_resources:
#   - description: documentation
#     ref: https://www.openpolicyagent.org/projects/regal/rules/imports/circular-import
# schemas:
#   - input: schema.regal.ast
package regal.rules.imports["circular-import"]

import rego.v2

import data.regal.ast
import data.regal.result
import data.regal.util

# METADATA
# description: collects refs from module, if any
aggregate contains {"refs": _refs} if _refs != {}

# METADATA
# schemas:
#   - input: schema.regal.aggregate
aggregate_report contains violation if {
	# 2+ files required in the aggregated set for a circular import to be possible
	count(_aggregated) > 1

	some group in _groups

	count(group) > 1

	sorted_group := sort(group)

	[file, referenced_location] := [file_loc |
		some vertices_one in sorted_group
		some vertices_two in sorted_group
		file_loc := _package_locations[vertices_one][vertices_two]
	][0]

	violation := result.fail(rego.metadata.chain(), {
		"description": $"Circular import detected in: {concat(", ", sorted_group)}",
		"location": object.union(util.to_location_no_text(referenced_location), {"file": file}),
	})
}

# METADATA
# schemas:
#   - input: schema.regal.aggregate
aggregate_report contains violation if {
	# this rule tests for self dependencies
	some group in _groups

	count(group) == 1

	some pkg in group # this will be the only package

	pkg in _import_graph[pkg] # without this, check below is extremely expensive!

	[file, referenced_location] := _package_locations[pkg][pkg]

	violation := result.fail(rego.metadata.chain(), {
		"description": $"Circular self-dependency in: {pkg}",
		"location": object.union(util.to_location_no_text(referenced_location), {"file": file}),
	})
}

_refs[str] contains ref.location if {
	some ref
	ast.found.refs[_][ref].value[0].value == "data"
	ast.static_ref(ref.value)

	str := concat(".", [term.value | some term in ref.value])
}

_refs[ref] contains imported.path.location if {
	some imported in ast.imports

	imported.path.value[0].value == "data"

	ref := concat(".", [term.value | some term in imported.path.value])
}

# METADATA
# schemas:
#   - input: schema.regal.aggregate
_package_locations[referenced_pkg][package_name] := [file, util.any_set_item(referenced_locations)] if {
	some file, pkg in _aggregated

	package_name := _common[file].package_name_full

	some referenced_pkg, referenced_locations in pkg.refs

	# multiple files may declare the same package and reference the same
	# package, so pick the first one to keep the result unique
	file == min({other | some other in _files_by_package[package_name]; _aggregated[other].refs[referenced_pkg]})
}

_files_by_package[package_name] contains file if {
	some file, _ in _aggregated

	package_name := _common[file].package_name_full
}

# METADATA
# schemas:
#   - input: schema.regal.aggregate
_import_graph[package_name] contains str if {
	some file, pkg in _aggregated

	package_name := _common[file].package_name_full

	some str, _ in pkg.refs
}

_reachable_index[pkg] := graph.reachable(_import_graph, {pkg}) if some pkg, _ in _import_graph

_groups contains group if {
	some pkg, _ in _import_graph

	pkg in _reachable_index[pkg] # self-reachable

	# only consider packages that have edges to other packages,
	# even if only to themselves
	_import_graph[pkg] != {}

	group := {vertices |
		some vertices in graph.reachable(_import_graph, {pkg})
		pkg in _reachable_index[vertices]
	}
}

# METADATA
# schemas:
#   - input: schema.regal.aggregate
_aggregated[file] := agg if {
	# we know that there is only one aggregate of this type per file,
	# so we can simplify things some for our callers
	some file
	agg := input.aggregates_internal[file]["imports/circular-import"][_]
}

_common[file] := agg if {
	some file
	agg := input.aggregates_internal[file].common[_]
}
