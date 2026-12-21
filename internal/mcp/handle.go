package mcp

import (
	"context"
	"fmt"

	"github.com/open-policy-agent/opa/v1/ast"

	"github.com/open-policy-agent/regal/internal/ogre"
	"github.com/open-policy-agent/regal/pkg/linter"
	"github.com/open-policy-agent/regal/pkg/roast/rast"
	"github.com/open-policy-agent/regal/pkg/version"
)

// handle evaluates the request. If the Rego needs something that it can't get itself, like the violations from
// linting, it is provided, and the request is evaluated again.
func (s *server) handle(ctx context.Context, request ast.Object) (ast.Value, error) {
	result, err := s.eval(ctx, request, s.regalContext())
	if err != nil {
		return nil, err
	}

	requirements, _ := rast.GetValue[ast.Object](result, "requirements")
	paths, hasPaths := ast.Value(nil), false

	if requirements != nil {
		paths, hasPaths = rast.GetValue[ast.Value](requirements, "lint")
	}

	if hasPaths {
		var provided [2]*ast.Term

		if l, _, _, err := linter.NewLinter().WithWorkspace(s.root, linter.WorkspaceOptions{}); err != nil {
			provided = rast.Item("error", ast.StringTerm(err.Error()))
		} else if l, err = l.Prepare(ctx); err != nil {
			provided = rast.Item("error", ast.StringTerm(err.Error()))
		} else if violations, err := lintViolations(ctx, l, s.root, paths); err != nil {
			provided = rast.Item("error", ast.StringTerm(err.Error()))
		} else {
			provided = rast.Item("violations", violations)
		}

		if result, err = s.eval(ctx, request, s.regalContext(provided)); err != nil {
			return nil, err
		}
	}

	if response, ok := rast.GetValue[ast.Value](result, "response"); ok {
		return response, nil
	}

	return nil, nil //nolint:nilnil // there is no response, which is for the caller to decide on
}

func (s *server) eval(ctx context.Context, request, regal ast.Object) (ast.Object, error) {
	input := request.Copy()
	rast.Insert(input, "regal", ast.NewTerm(regal))

	return s.query.Evaluator().WithInput(input).Eval(ctx, func(r ogre.ResultNoContext) (ast.Object, error) {
		obj, ok := r.Value.(ast.Object)
		if !ok {
			return nil, fmt.Errorf("expected object result, got %T", r.Value)
		}

		return obj, nil
	})
}

// regalContext is what the server provides in `input.regal`, and it is complete when it is added to the input.
func (s *server) regalContext(extra ...[2]*ast.Term) ast.Object {
	return ast.NewObject(append([][2]*ast.Term{
		rast.Item("version", ast.StringTerm(version.New().Version)),
		rast.Item("environment", ast.ObjectTerm(rast.Item("workspace_root_path", ast.StringTerm(s.root)))),
	}, extra...)...)
}
