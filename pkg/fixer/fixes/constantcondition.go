package fixes

import (
	"context"
	"errors"
	"slices"
	"strings"

	"github.com/open-policy-agent/opa/v1/ast"
	"github.com/open-policy-agent/opa/v1/rego"

	"github.com/open-policy-agent/regal/internal/parse"
	"github.com/open-policy-agent/regal/pkg/report"
)

type ConstantCondition struct{}

// A template string is constant too, but may call any function, and those must not run here.
var comparisonsOnly = &ast.Capabilities{Builtins: []*ast.Builtin{
	ast.Equality, ast.Equal, ast.NotEqual, ast.GreaterThan, ast.GreaterThanEq, ast.LessThan, ast.LessThanEq,
}}

func (*ConstantCondition) Name() string {
	return "constant-condition"
}

func (p *ConstantCondition) Fix(fc *FixCandidate, opts *RuntimeOptions) ([]FixResult, error) {
	if opts == nil {
		return nil, errors.New("missing runtime options")
	}

	lines := strings.Split(fc.Contents, "\n")
	locations := slices.DeleteFunc(slices.Clone(opts.Locations), func(loc report.Location) bool {
		return neverHolds(textAt(lines, loc))
	})

	lines, fixed := removeLocations(lines, locations)
	if !fixed {
		return nil, nil
	}

	return []FixResult{{Title: p.Name(), Root: opts.BaseDir, Contents: strings.Join(lines, "\n")}}, nil
}

// neverHolds returns true if the constant condition is false, like `1 == 2`. Removing it could make the rule succeed.
func neverHolds(condition string) bool {
	opts := parse.Options()
	opts.AllFutureKeywords = true

	body, err := ast.ParseBodyWithOpts(condition, opts)
	if err != nil {
		return false
	}

	rs, err := rego.New(rego.ParsedQuery(body), rego.Capabilities(comparisonsOnly)).Eval(context.Background())
	if err != nil {
		return false
	}

	if len(rs) == 0 {
		return true
	}

	holds, isBool := rs[0].Expressions[0].Value.(bool)

	return isBool && !holds
}

// textAt returns the text at the given location, or an empty string if the location is not found in lines.
func textAt(lines []string, loc report.Location) string {
	if loc.End == nil || loc.Row < 1 || loc.End.Row < loc.Row || loc.End.Row > len(lines) {
		return ""
	}

	text := strings.Join(lines[loc.Row-1:loc.End.Row], "\n")
	start, end := loc.Column-1, len(text)-len(lines[loc.End.Row-1])+loc.End.Column-1

	if start < 0 || end < start || end > len(text) {
		return ""
	}

	return text[start:end]
}
