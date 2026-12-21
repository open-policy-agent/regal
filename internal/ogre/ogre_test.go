package ogre_test

import (
	"testing"

	"github.com/open-policy-agent/opa/v1/ast"
	"github.com/open-policy-agent/opa/v1/topdown"

	"github.com/open-policy-agent/regal/internal/ogre"
	"github.com/open-policy-agent/regal/internal/parse"
	"github.com/open-policy-agent/regal/internal/test/must"
	"github.com/open-policy-agent/regal/pkg/config"
	"github.com/open-policy-agent/regal/pkg/linter/params"
	"github.com/open-policy-agent/regal/pkg/roast/rast"
	"github.com/open-policy-agent/regal/pkg/roast/transform"
)

var (
	eq        = ast.RefTerm(ast.VarTerm(ast.Equality.Name))
	lintQuery = []*ast.Expr{{ // lint = data.regal.main.lint.
		Terms: []*ast.Term{eq, ast.VarTerm("lint"), ast.RefTerm(
			ast.DefaultRootDocument,
			ast.InternedTerm("regal"),
			ast.InternedTerm("main"),
			ast.InternedTerm("lint"),
		)},
	}}
)

// TestEval tries to mimic a Regal lint evaluation using ogre isolated from the rest of Regal,
// or as much as is possible anyway.
func TestEval(t *testing.T) {
	t.Parallel()

	ctx := t.Context()
	pol := "package foo\n\nx = 1"
	qry := must.Return(ogre.New(lintQuery).
		WithPrintHook(topdown.NewPrintHook(t.Output())).
		WithStore(ogre.NewStoreFromObject(mockData(t))).
		Prepare(ctx))(t)

	_, _ = qry.Evaluator().
		WithInput(must.Return(transform.ToAST("p.rego", pol, parse.MustParseModule(pol), false))(t)).
		EvalWith(ctx, t, func(r ogre.Result[*testing.T]) (*testing.T, error) {
			obj, ok := r.Value.(ast.Object)
			must.Equal(r.Context, true, ok, "expected result to be an object")

			violations, ok := rast.GetValue[ast.Set](obj, "violations")

			must.Equal(r.Context, true, ok, "expected violations in result")
			must.Equal(r.Context, 3, violations.Len(), "number of violations")

			return t, nil
		})
}

func mockData(t *testing.T) ast.Object {
	t.Helper()

	conf := must.Return(config.FromPath("../../bundle/regal/config/provided/data.yaml"))(t)

	return ast.NewObject(
		rast.Item("eval", ast.ObjectTerm(rast.Item("params", params.NoneTerm))),
		rast.Item("internal", ast.ObjectTerm(
			rast.Item("combined_config", ast.NewTerm(conf.ToValue())),
			rast.Item("user_config", ast.ObjectTerm(
				rast.Item("rules", ast.InternedEmptyObject),
			)),
			rast.Item("capabilities", config.OpaCapsForThisVersionTerm()),
			rast.Item("path_prefix", ast.InternedTerm("")),
			rast.Item("prepared", ast.ObjectTerm(
				rast.Item("rules_to_run", ast.ObjectTerm(
					rast.Item("idiomatic", ast.SetTerm(
						ast.InternedTerm("directory-package-mismatch"),
					)),
					rast.Item("style", ast.SetTerm(
						ast.InternedTerm("opa-fmt"),
						ast.InternedTerm("use-assignment-operator"),
					)),
				)),
			)),
		)),
	)
}
