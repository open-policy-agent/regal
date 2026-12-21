package testgen

import (
	"context"
	"encoding/json/v2"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"

	"github.com/open-policy-agent/opa/v1/ast"
	"github.com/open-policy-agent/opa/v1/dependencies"
	"github.com/open-policy-agent/opa/v1/format"
	"github.com/open-policy-agent/opa/v1/util"

	"github.com/open-policy-agent/regal/internal/compile"
	"github.com/open-policy-agent/regal/internal/io"
	"github.com/open-policy-agent/regal/internal/lsp/input"
)

type (
	TestModuleOptions struct {
		Module        *ast.Module
		AllModules    map[string]*ast.Module
		WorkspacePath string
		FileURI       string
		InputManager  *input.Manager
	}
	TestCreationOptions struct {
		RuleName      string
		PackagePath   string
		WorkspacePath string
		FileURI       string
		Rule          *ast.Rule
		Compiler      *ast.Compiler
		InputManager  *input.Manager
	}
)

func CreateTestModule(ctx context.Context, opts TestModuleOptions) (string, error) {
	if len(opts.Module.Rules) == 0 {
		return "", errors.New("no rules found in this file")
	}

	compiler := compile.NewCompilerWithRegalBuiltins()
	compiler.Compile(opts.AllModules)

	if compiler.Failed() {
		return "", fmt.Errorf("compilation failed: %w", compiler.Errors)
	}

	compiledModule, ok := compiler.Modules[opts.FileURI]
	if !ok {
		return "", fmt.Errorf("compiled module not found for %q", opts.FileURI)
	}

	packagePath := opts.Module.Package.Path.String()

	b := new(strings.Builder)
	b.WriteString(BuildTestHeader(packagePath))

	var ruleErrs []error

	successCount := 0

	for _, rule := range compiledModule.Rules {
		ruleName := rule.Head.Name.String()

		testFunction, err := CreateTestFunction(ctx, TestCreationOptions{
			RuleName:      ruleName,
			PackagePath:   packagePath,
			WorkspacePath: opts.WorkspacePath,
			FileURI:       opts.FileURI,
			Rule:          rule,
			Compiler:      compiler,
			InputManager:  opts.InputManager,
		})
		if err != nil {
			ruleErrs = append(ruleErrs, fmt.Errorf("rule %s: %w", ruleName, err))

			continue
		}

		io.WriteStrings(b, "\n\n", testFunction)

		successCount++
	}

	if successCount == 0 {
		return "", fmt.Errorf("failed to create any tests: %w", errors.Join(ruleErrs...))
	}

	return b.String(), errors.Join(ruleErrs...)
}

func BuildTestHeader(packagePath string) string {
	testPackage := createTestPackage(packagePath)

	return fmt.Sprintf(`package %s

import %s`, testPackage, packagePath)
}

func CreateTestFunction(ctx context.Context, opts TestCreationOptions) (string, error) {
	if opts.Rule == nil || opts.Compiler == nil {
		return "", errors.New("dependency analysis requires Rule and Compiler to be provided")
	}

	withClauses, err := analyzeDependencies(ctx, opts)
	if err != nil {
		return "", fmt.Errorf("failed to analyze dependencies: %w", err)
	}

	testFunction := buildTestFunction(opts, withClauses)
	completeTest := BuildTestHeader(opts.PackagePath) + "\n\n" + testFunction

	formatted, err := format.Source("test.rego", util.StringToByteSlice(completeTest))
	if err != nil {
		// Array access syntax like input.permissions[0] can cause parsing issues:
		// input skeleton doesn't handle arrays, so writing input.permissions.0
		// would result in invalid rego. Falling back here if test generation creates
		// invalid rego.
		//
		// TODO: handle array access in withClause generation and input.json skeleton
		testFunction = buildTestFunction(opts, []string{})
		completeTest = BuildTestHeader(opts.PackagePath) + "\n\n" + testFunction

		formatted, err = format.Source("test.rego", util.StringToByteSlice(completeTest))
		if err != nil {
			return "", fmt.Errorf("failed to format basic test: %w", err)
		}
	}

	lines := strings.Split(util.ByteSliceToString(formatted), "\n")
	for i, line := range lines {
		if strings.HasPrefix(strings.TrimSpace(line), "test_") {
			return strings.Join(lines[i:], "\n"), nil
		}
	}

	return testFunction, nil
}

func analyzeDependencies(ctx context.Context, opts TestCreationOptions) ([]string, error) {
	refs, err := dependencies.Base(opts.Compiler, opts.Rule)
	if err != nil {
		return nil, fmt.Errorf("failed to analyze rule dependencies: %w", err)
	}

	headRefs, err := dependencies.Base(opts.Compiler, opts.Rule.Head)
	if err != nil {
		return nil, fmt.Errorf("failed to analyze rule head dependencies: %w", err)
	}

	refs = append(refs, headRefs...)

	var inputData map[string]any

	if opts.InputManager != nil {
		if inputPath := opts.InputManager.FindForPath(opts.FileURI); inputPath != "" {
			if raw, err := ast.JSON(opts.InputManager.Get(ctx, inputPath)); err == nil {
				inputData, _ = raw.(map[string]any)
			}
		}
	}

	dataData := findDataFile(opts.WorkspacePath)

	var withClauses []string

	for _, ref := range refs {
		if len(ref) < 2 {
			continue
		}

		if ref[0].Equal(ast.InputRootDocument) {
			path := buildRefPath("input", ref[1:])
			if value := lookupValueFromData(inputData, ref[1:]); value != nil {
				withClauses = append(withClauses, path+" as "+formatValue(value))
			}
		}

		if ref[0].Equal(ast.DefaultRootDocument) {
			path := buildRefPath("data", ref[1:])
			if value := lookupValueFromData(dataData, ref[1:]); value != nil {
				withClauses = append(withClauses, path+" as "+formatValue(value))
			}
		}
	}

	return withClauses, nil
}

func buildRefPath(root string, terms ast.Ref) string {
	parts := append(make([]string, 0, 1+len(terms)), root)

	for _, term := range terms {
		key := strings.Trim(term.Value.String(), `"`)
		parts = append(parts, key)
	}

	return strings.Join(parts, ".")
}

func lookupValueFromData(data map[string]any, terms ast.Ref) any {
	if data == nil || len(terms) == 0 {
		return nil
	}

	node := data

	for _, term := range terms[:len(terms)-1] {
		key := strings.Trim(term.Value.String(), `"`)
		if child, ok := node[key].(map[string]any); !ok {
			return nil
		} else {
			node = child
		}
	}

	leaf := strings.Trim(terms[len(terms)-1].Value.String(), `"`)

	return node[leaf]
}

func formatValue(value any) string {
	switch v := value.(type) {
	case string:
		return strconv.Quote(v)
	case float64, bool:
		return fmt.Sprintf("%v", v)
	default:
		if jsonBytes, err := json.Marshal(v); err == nil {
			return util.ByteSliceToString(jsonBytes)
		}

		return `"unknown"`
	}
}

func buildTestFunction(opts TestCreationOptions, withClauses []string) string {
	testName := createTestName(opts.RuleName)
	ruleCall := createRuleCall(opts.PackagePath, opts.RuleName)

	var withClause string
	if len(withClauses) > 0 {
		withClause = " with " + strings.Join(withClauses, " with ")
	}

	return fmt.Sprintf(`%s if {
    %s%s
}`, testName, ruleCall, withClause)
}

func findDataFile(workspacePath string) map[string]any {
	dataPath := filepath.Join(workspacePath, "data.json")
	if content, err := os.ReadFile(dataPath); err == nil {
		var data map[string]any
		if err := json.Unmarshal(content, &data); err == nil {
			return data
		}
	}

	return nil
}

func getLastPackagePart(packagePath string) string {
	parts := strings.Split(packagePath, ".")
	if len(parts) == 0 {
		return ""
	}

	return parts[len(parts)-1]
}

func createTestPackage(packagePath string) string {
	lastPart := getLastPackagePart(packagePath)
	if lastPart == "" {
		return "test"
	}

	return lastPart + "_test"
}

func createTestName(ruleName string) string {
	return "test_" + ruleName
}

func createRuleCall(packagePath, ruleName string) string {
	packageName := getLastPackagePart(packagePath)
	if packageName == "" {
		return ruleName
	}

	return fmt.Sprintf("%s.%s", packageName, ruleName)
}
