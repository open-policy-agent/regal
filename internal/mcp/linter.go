package mcp

import (
	"context"
	"fmt"
	"path/filepath"
	"strings"

	"github.com/open-policy-agent/opa/v1/ast"

	"github.com/open-policy-agent/regal/pkg/linter"
	"github.com/open-policy-agent/regal/pkg/roast/rast"
)

const sep = string(filepath.Separator)

// lintViolations lints the paths, which are relative to the root or absolute. A path outside the root is an error,
// as the model should only be able to lint the workspace.
func lintViolations(ctx context.Context, l linter.Linter, root string, paths ast.Value) (*ast.Term, error) {
	array, ok := paths.(*ast.Array)
	if !ok {
		return nil, fmt.Errorf("expected an array of paths, got %v", paths)
	}

	var files []string

	for s := range array.Len() {
		path, ok := array.Elem(s).Value.(ast.String)
		if !ok {
			continue
		}

		p := string(path)
		if !filepath.IsAbs(p) {
			p = filepath.Join(root, p)
		}

		if rel, err := filepath.Rel(root, p); err != nil || rel == ".." || strings.HasPrefix(rel, ".."+sep) {
			return nil, fmt.Errorf("path is outside the workspace: %s", path)
		}

		files = append(files, p)
	}

	report, err := l.WithInputPaths(files).Lint(ctx)
	if err != nil {
		return nil, err
	}

	if len(report.Violations) == 0 {
		return ast.InternedEmptyArray, nil
	}

	violations := make([]*ast.Term, len(report.Violations))
	for i := range report.Violations {
		violations[i] = ast.NewTerm(rast.StructToValue(report.Violations[i]))
	}

	return ast.ArrayTerm(violations...), nil
}
