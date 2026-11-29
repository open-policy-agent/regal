package linter_test

import (
	"path/filepath"
	"testing"

	"github.com/open-policy-agent/regal/internal/test/assert"
	"github.com/open-policy-agent/regal/internal/test/must"
	"github.com/open-policy-agent/regal/pkg/config"
	regal "github.com/open-policy-agent/regal/pkg/linter"
	"github.com/open-policy-agent/regal/pkg/report"
	"github.com/open-policy-agent/regal/pkg/reporter"
	"github.com/open-policy-agent/regal/pkg/version"
)

// 736486708 ns/op	2348230496 B/op	51198148 allocs/op // OPA v1.12.2
// 563373188 ns/op	1962281168 B/op	46929220 allocs/op // AST aggregates refactor
// 461607500 ns/op	1543793525 B/op	36938279 allocs/op // Performance refactor + follow-up
func BenchmarkRegalLintingItself(b *testing.B) {
	for b.Loop() {
		linter := regal.NewLinter().
			WithInputPaths([]string{"../../bundle"}).
			WithUserConfig(must.Return(config.FromPath(filepath.Join("..", "..", ".regal", "config.yaml")))(b))

		assert.NumViolations(b, 0, must.Return(linter.Lint(b.Context()))(b))
	}
}

// 694275500 ns/op	2568604236 B/op	52506343 allocs/op // OPA v1.10.0
// 656495042 ns/op	2309640068 B/op	50264746 allocs/op // OPA v1.12.2
// 497374153 ns/op	1923188613 B/op	45981278 allocs/op // AST aggregates refactor
// 486491514 ns/op	1906786789 B/op	45640947 allocs/op // OPA v1.13.1 + fixes
// 420959403 ns/op	1534395760 B/op	36917131 allocs/op // Performance refactor
// 403029542 ns/op	1494994832 B/op	35884349 allocs/op // Performance refactor follow-up
// 403083139 ns/op	1520423272 B/op	36511766 allocs/op // 3 new rules added
// 350271889 ns/op	1180526954 B/op	33308189 allocs/op // 2 new rules added
// 371014222 ns/op	1246251634 B/op	35248709 allocs/op // Lots of new Rego code (to lint) added
// 370440556 ns/op	1247207368 B/op	35345393 allocs/op // ... some time later ...
// 367091361 ns/op	1236597106 B/op	34901438 allocs/op // Unified aggregates
// 364328681 ns/op	1212708122 B/op	33820873 allocs/op // Ridiculous _ = value.terms hack
// 404955889 ns/op	1305418672 B/op	35569623 allocs/op // Future and/or introduced
// 397163042 ns/op	1306646109 B/op	35574049 allocs/op // OPA v1.20.1
// 376966625 ns/op	1251852949 B/op	34368833 allocs/op // OPA perf PRs merged
// 421812986 ns/op	1424521477 B/op	38601015 allocs/op // OPA v1.20.1 + more rules
// 395505430 ns/op	1356996173 B/op	37101749 allocs/op // OPA v1.21.0
// 348654292 ns/op	 820025240 B/op	17454057 allocs/op // OPA v1.22.0 (!!!)
// 342811472 ns/op	 805012312 B/op	16824305 allocs/op // ObjectKeysIterator pool
// 334947014 ns/op	 771351845 B/op	15413130 allocs/op // Eval operands pool
// 339785847 ns/op	 767327450 B/op	14674995 allocs/op // OPA v1.23.0
// 349874181 ns/op	 792624914 B/op	15171986 allocs/op // OPA v1.23.3
// 349419681 ns/op	 812351920 B/op	15585031 allocs/op
func BenchmarkRegalLintingItselfPrepareOnce(b *testing.B) {
	benchmarkLint(b, bundleLinter(b, true).MustPrepare(b.Context()))
}

// 65815866 ns/op   43852693 B/op    1025467 allocs/op // OPA v1.10.0
// 64977849 ns/op   38570571 B/op     932404 allocs/op // OPA v1.12.2
// 61936272 ns/op   38191932 B/op     921084 allocs/op // OPA v1.13.1
// 75080301 ns/op   47586984 B/op    1064790 allocs/op // OPA v1.20.1
// 54175355 ns/op   33455758 B/op     661961 allocs/op // JSON & YAML improvements
// 60981116 ns/op	38417144 B/op	  735675 allocs/op // No skipped stages
// 45802620 ns/op	30056136 B/op	  565168 allocs/op // Skip compiler stages
// 40271718 ns/op	26811090 B/op	  508564 allocs/op // No skipped stages, no LSP modules
// 30556994 ns/op	20161949 B/op	  380834 allocs/op // With skipped stages, no LSP modules
func BenchmarkOnlyPrepare(b *testing.B) {
	linter := bundleLinter(b, true)

	b.Run("no skipped stages", func(b *testing.B) {
		for b.Loop() {
			linter.MustPrepare(b.Context())
		}
	})

	b.Run("with skipped stages", func(b *testing.B) {
		// equivalent to building with:
		// go build -ldflags "-X 'github.com/open-policy-agent/regal/pkg/version.Version=0.99.0'"
		version.Version = "0.99.0"

		for b.Loop() {
			linter.MustPrepare(b.Context())
		}

		version.Version = ""
	})
}

// 127396828 ns/op	300739526 B/op	 5938689 allocs/op // OPA v1.10.0
// 123784616 ns/op	284724624 B/op	 5918990 allocs/op // OPA v1.12.2
// _95888368 ns/op	156125725 B/op	 3331213 allocs/op // With Rego prepare eval phase (!!!)
// 127176516 ns/op	248721019 B/op	 5151370 allocs/op // OPA v1.20.1
// 108518633 ns/op	239342594 B/op	 4861735 allocs/op // OPA v1.21.0
func BenchmarkRegalNoEnabledRules(b *testing.B) {
	benchmarkLint(b, bundleLinter(b, false).WithDisableAll(true))
}

// 53643340 ns/op	256599746 B/op	 4910862 allocs/op // OPA v1.10.0
// 53197442 ns/op	245969548 B/op	 4984253 allocs/op // OPA v1.12.2
// 32465720 ns/op	118513114 B/op	 2409371 allocs/op // With Rego prepare eval phase
func BenchmarkRegalNoEnabledRulesPrepareOnce(b *testing.B) {
	benchmarkLint(b, bundleLinter(b, false).WithDisableAll(true).MustPrepare(b.Context()))
}

// Runs a separate benchmark for each rule in the bundle. Note that this will take *several* minutes to run,
// meaning you do NOT want to do this more than occasionally. You may however find it helpful to use this with
// a single, or handful of rules to get a better idea of how long they take to run, and relative to each other.
func BenchmarkEachRule(b *testing.B) {
	linter := bundleLinter(b, true).WithDisableAll(true).MustPrepare(b.Context())

	for _, category := range config.Embedded().Rules {
		for ruleName := range category {
			// Uncomment / modify this to benchmark specific rule(s) only
			//
			// if categoryName != "performance" {
			// 	continue
			// }
			// if ruleName != "non-loop-expression" {
			// 	continue
			// }
			b.Run(ruleName, func(b *testing.B) {
				benchmarkLint(b, linter.WithEnabledRules(ruleName))
			})
		}
	}
}

func bundleLinter(b *testing.B, withConfig bool) regal.Linter {
	b.Helper()

	linter := regal.NewLinter().WithInputPaths([]string{"../../bundle"})

	if withConfig {
		config := must.Return(config.FromPath(filepath.Join("..", "..", ".regal", "config.yaml")))(b)
		linter = linter.WithUserConfig(config)
	}

	return linter
}

func benchmarkLint(b *testing.B, l regal.Linter) {
	b.Helper()

	var rep report.Report
	for b.Loop() {
		rep = must.Return(l.Lint(b.Context()))(b)
	}

	if len(rep.Violations) > 0 {
		_ = reporter.NewCompactReporter(b.Output()).Publish(b.Context(), rep)

		b.Fatalf("Expected no violations, but got %d", len(rep.Violations))
	}
}
