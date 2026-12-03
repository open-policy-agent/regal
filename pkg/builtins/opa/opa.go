package opa

import "github.com/open-policy-agent/opa/v1/ast"

// NOTE(anders):
// Set CanSkipBctx on the built-in functions that we use in Regal, as we need neither cancellation checks nor the
// inter-query cache (the only two uses of the BuiltinContext parameter for these functions). Building the context
// for no good reason hurts performance. Long-term I hope we find a more robust solution, as this feels rather
// brittle. And not just that, but global-only toggles mean we can't decide what to use based on context. While we
// aren't likely to ever care for cancellation when evaluating our own Rego, this could make sense for e.g. the
// "Evaluate" code lens in the language server, where user code is evaluated.
// UPDATE(2026-12-03): This has now been greatly improved in OPA with https://github.com/open-policy-agent/opa/pull/9537
// but there's still a measurable impact on performance, so leaving this be for now.
func init() {
	// Unwanted cancellation checks
	ast.Concat.CanSkipBctx, ast.Replace.CanSkipBctx = true, true
	ast.NumbersRange.CanSkipBctx, ast.RegexReplace.CanSkipBctx = true, true

	// Unwanted inter query cache checks
	ast.GlobMatch.CanSkipBctx, ast.RegexMatch.CanSkipBctx = true, true
	ast.RegexFind.CanSkipBctx, ast.RegexSplit.CanSkipBctx = true, true
}
