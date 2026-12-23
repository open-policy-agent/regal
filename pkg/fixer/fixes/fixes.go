package fixes

import (
	"slices"
	"strings"

	"github.com/open-policy-agent/opa/v1/ast"
	"github.com/open-policy-agent/opa/v1/util"

	"github.com/open-policy-agent/regal/internal/lsp/clients"
	"github.com/open-policy-agent/regal/pkg/config"
	"github.com/open-policy-agent/regal/pkg/report"
)

type (
	// Fix is the interface that must be implemented by all fixes.
	Fix interface {
		// Name returns the unique name for the fix, this should correlate with the
		// violation title & rule name that the fix is meant to address.
		Name() string
		Fix(fc *FixCandidate, opts *RuntimeOptions) ([]FixResult, error)
	}
	// RuntimeOptions are the options that are passed to the Fix method when the Fix is executed.
	// Location based fixes will have the locations populated by the caller.
	RuntimeOptions struct {
		Config *config.Config
		// BaseDir is the base directory for the files being fixed. This is often the same as the
		// workspace root directory, but not necessarily.
		BaseDir   string
		Locations []report.Location
		Client    clients.Identifier
	}
	// FixCandidate is the input to a Fix method and represents a file in need of fixing.
	FixCandidate struct {
		Filename    string
		Contents    string
		RegoVersion ast.RegoVersion
	}
	// Rename represents a file that has been moved (renamed).
	Rename struct {
		FromPath string
		ToPath   string
	}
	// FixResult is returned from the Fix method and contains the new contents or fix recommendations.
	// In future this might support diff based updates.
	FixResult struct {
		// Rename is used to indicate that a rename operation should be performed by the **caller**.
		// An example of this would be the DirectoryPackageMismatch fix, which in the context of
		// `regal fix` renames files as part of the fix, while when invoked as a LSP Code Action will
		// defer the actual rename back to the client.
		Rename *Rename
		// Title is the name of the fix applied.
		Title string
		// Root is the project root of the file fixed. This is persisted for presentation purposes,
		// as it makes it easier to understand the context of the fix.
		Root string
		// Contents is the new contents of the file. May be nil or identical to the original contents,
		// as not all fixes involve content changes. It is the responsibility of the caller to handle
		// this.
		Contents string
	}
)

var (
	defaultFixes = [...]Fix{
		&Fmt{},
		&Fmt{
			// this effectively maps the fix for violations from the
			// use-rego-v1 rule to just format the file.
			NameOverride: "use-rego-v1",
		},
		&UseAssignmentOperator{},
		&NoWhitespaceComment{},
		&DirectoryPackageMismatch{},
		&NonRawRegexPattern{},
		&PreferEqualsComparison{},
		&RedundantExistenceCheck{},
		&ConstantCondition{},
	}
	defaultFormatterFixes = [...]Fix{
		&Fmt{},
		&UseAssignmentOperator{},
		&NoWhitespaceComment{},
		&NonRawRegexPattern{},
		&PreferEqualsComparison{},
		&RedundantExistenceCheck{},
		&ConstantCondition{},
	}
)

// NewDefaultFixes returns a list of default fixes that are applied by the fix command.
func NewDefaultFixes() []Fix {
	return defaultFixes[:]
}

// NewDefaultFormatterFixes returns a list of default fixes that are applied by the formatter.
// Notably, this does not include fixers that move files around.
func NewDefaultFormatterFixes() []Fix {
	return defaultFormatterFixes[:]
}

// removeLocations cuts the text spanned by each location out of lines, returning the
// remaining lines and whether anything was removed. Locations spanning several rows
// have those rows collapsed into one. Removal happens bottom-up and right-to-left, so
// that cutting one location doesn't invalidate the coordinates of those before it.
// Text for which the optional keep function returns true is left in place.
func removeLocations(lines []string, locations []report.Location, keep func(string) bool) ([]string, bool) {
	sorted := util.SortedStableFunc(slices.Clone(locations), func(a, b report.Location) int {
		if a.Row != b.Row {
			return b.Row - a.Row
		}

		return b.Column - a.Column
	})

	fixed := false

	for _, loc := range sorted {
		if loc.End == nil {
			continue
		}

		startRow, endRow := loc.Row-1, loc.End.Row-1
		if startRow < 0 || endRow < startRow || endRow >= len(lines) {
			continue
		}

		startCol, endCol := loc.Column-1, loc.End.Column-1
		if startCol < 0 || startCol >= len(lines[startRow]) || endCol < 0 || endCol > len(lines[endRow]) {
			continue
		}

		rest := lines[endRow][endCol:]

		text := strings.TrimSuffix(strings.Join(lines[startRow:endRow+1], "\n")[startCol:], rest)
		if keep != nil && keep(text) {
			continue
		}

		merged := lines[startRow][:startCol] + rest
		lines = append(lines[:startRow], append([]string{merged}, lines[endRow+1:]...)...)

		fixed = true
	}

	return lines, fixed
}
