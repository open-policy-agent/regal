package fixes

import (
	"context"
	"errors"
	"strings"

	"github.com/open-policy-agent/opa/v1/ast"
	"github.com/open-policy-agent/opa/v1/rego"

	"github.com/open-policy-agent/regal/internal/parse"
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

	lines, fixed := removeLocations(strings.Split(fc.Contents, "\n"), opts.Locations, neverHolds)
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
