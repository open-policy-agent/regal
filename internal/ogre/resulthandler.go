package ogre

import "github.com/open-policy-agent/opa/v1/ast"

type (
	// Result carries the [ast.Value] of a single evaluation result
	// along with the context that was passed to the evaluator.
	Result[C any] struct {
		Value   ast.Value // The Value carrying the evaluation result.
		Context C         // The context that was passed to the evaluator.
	}
	// ResultNoContext is a Result with no context.
	ResultNoContext = Result[struct{}]
	// ResultMapper maps a [Result[C]] to a value of type T (or an error).
	ResultMapper[T, C any] func(Result[C]) (T, error)
)
