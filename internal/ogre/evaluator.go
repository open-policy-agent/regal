// Package ogre is the Regal equivalence of OPA's rego package, providing a simplified
// interface for preparing and evaluating Rego queries in the context of Regal and its
// embedded policies and data.
package ogre

import (
	"cmp"
	"context"
	"errors"
	"fmt"

	"github.com/open-policy-agent/opa/v1/ast"
	"github.com/open-policy-agent/opa/v1/profiler"
	"github.com/open-policy-agent/opa/v1/storage"
	"github.com/open-policy-agent/opa/v1/topdown"

	_ "github.com/open-policy-agent/regal/pkg/builtins"
)

type Evaluator struct {
	txn      storage.Transaction
	input    ast.Value
	profiler *profiler.Profiler
	prepared *Query
}

var (
	errNoResultHandler = errors.New("result handler must be provided")
	errUnpreparedQuery = errors.New("query must be prepared before eval")
)

func (e *Evaluator) WithInput(input ast.Value) *Evaluator {
	e.input = input

	return e
}

func (e *Evaluator) WithProfiler(p *profiler.Profiler) *Evaluator {
	e.profiler = p

	return e
}

func (e *Evaluator) WithTransaction(txn storage.Transaction) *Evaluator {
	e.txn = txn

	return e
}

func (e *Evaluator) Profiler() *profiler.Profiler {
	return e.profiler
}

func (e *Evaluator) Eval[T any](ctx context.Context, f func(ResultNoContext) (T, error)) (r T, err error) {
	return e.EvalWith(ctx, struct{}{}, f)
}

func (e *Evaluator) EvalWith[T, C any](ctx context.Context, env C, f func(Result[C]) (T, error)) (r T, err error) {
	if f == nil {
		return r, errNoResultHandler
	}

	if e.prepared == nil {
		return r, errUnpreparedQuery
	}

	bound := e.prepared.bindingVar
	txnProvided := e.txn != nil

	txn := e.txn
	if !txnProvided {
		if txn, err = e.prepared.store.store.NewTransaction(ctx); err != nil {
			return r, err
		}
	}

	inputTerm, outputTerm := ast.TermPtrPool.Get(), ast.TermPtrPool.Get()
	inputTerm.Value = cmp.Or(e.input, ast.InternedEmptyObjectValue)

	defer func() {
		inputTerm.Value, outputTerm.Value = nil, nil
		ast.TermPtrPool.Put(inputTerm)
		ast.TermPtrPool.Put(outputTerm)

		if !txnProvided {
			e.prepared.store.store.Abort(ctx, txn)
		}
	}()

	err = topdown.NewQuery(e.prepared.query).
		WithCompiler(e.prepared.compiler).
		WithMetrics(e.prepared.metrics).
		WithInstrumentation(e.prepared.instrumentation).
		WithPrintHook(e.prepared.printHook).
		WithStore(e.prepared.store.store).
		WithTransaction(txn).
		WithBaseCache(e.prepared.store.BaseCache()).
		WithQueryTracer(e.profiler).
		WithInput(inputTerm).
		Iter(ctx, func(qr topdown.QueryResult) (err error) {
			if term, ok := qr[bound]; ok {
				outputTerm.Value = term.Value
			} else {
				err = fmt.Errorf("expected variable %q in result, got %v", bound, qr)
			}

			return err
		})
	if err != nil {
		return r, err
	}

	return f(Result[C]{Context: env, Value: outputTerm.Value})
}
