package config

import (
	"cmp"
	"context"
	"encoding/json/jsontext"
	"encoding/json/v2"
	"errors"
	"fmt"
	"path/filepath"
	"strings"

	"go.yaml.in/yaml/v4"

	"github.com/open-policy-agent/opa/v1/ast"
	outil "github.com/open-policy-agent/opa/v1/util"

	"github.com/open-policy-agent/regal/internal/capabilities"
	"github.com/open-policy-agent/regal/internal/encoding/util/node"
	"github.com/open-policy-agent/regal/internal/encoding/util/read"
	"github.com/open-policy-agent/regal/internal/encoding/util/write"
)

// unmarshalIntermediary is used to contain config data in a format used during unmarshalling.
// The internally loaded config data layout differs from the user-defined YAML.
type unmarshalIntermediary struct {
	// rules are unmarshalled as any since the defaulting needs to be extracted from here
	// and configured elsewhere in the struct.
	Rules        yaml.Node `yaml:"rules"`
	Project      *Project  `yaml:"project"`
	Capabilities struct {
		From struct {
			Engine  string `yaml:"engine"`
			Version any    `yaml:"version"`
			File    string `yaml:"file"`
			URL     string `yaml:"url"`
		} `yaml:"from"`
		Plus struct {
			Builtins []*ast.Builtin `yaml:"builtins"`
		} `yaml:"plus"`
		Minus struct {
			Builtins []struct {
				Name string `yaml:"name"`
			} `yaml:"builtins"`
		} `yaml:"minus"`
	} `yaml:"capabilities"`
	Ignore   Ignore    `yaml:"ignore"`
	Features *Features `yaml:"features,omitempty"`
}

var (
	errCapsURLFileConflict    = errors.New("capabilities from.url and from.file are mutually exclusive")
	errCapsURLVersionConflict = errors.New("capabilities from.url and from.version are mutually exclusive")
	errCapsURLEngineConflict  = errors.New("capabilities from.url and from.engine are mutually exclusive")
	errCapsFileEngineConflict = errors.New("capabilities from.file and from.engine are mutually exclusive")
	errCapsEngineNoVersion    = errors.New("please set the version for the engine from which to load capabilities")
	errCapsVersionNotString   = errors.New("capabilities: from.version must be a string")
	errCapsBadVersion         = errors.New("capabilities: from.version must be a valid OPA version (with a 'v' prefix)")
)

func (c *Config) String() string {
	yamlBytes, err := yaml.Dump(c)
	if err != nil {
		return fmt.Sprintf("error marshaling config: %v", err)
	}

	return outil.ByteSliceToString(yamlBytes)
}

func (c Config) MarshalYAML() (any, error) {
	a := struct {
		Rules        *yaml.Node    `yaml:"rules"`
		Project      *Project      `yaml:"project,omitempty"`
		Capabilities *Capabilities `yaml:"capabilities,omitempty"`
		Ignore       Ignore        `yaml:"ignore,omitempty"`
		Features     *Features     `yaml:"features,omitempty"`
	}{
		Rules:        &yaml.Node{Kind: yaml.MappingNode},
		Project:      c.Project,
		Capabilities: c.Capabilities,
		Ignore:       c.Ignore,
		Features:     c.Features,
	}

	if c.Defaults.Global.Level != "" {
		level := c.Defaults.Global.Level
		a.Rules.Content = append(a.Rules.Content, node.String("default"), node.LevelMapping(level))
	}

	for _, catName := range outil.KeysSorted(c.Rules) {
		catRules := c.Rules[catName]
		a.Rules.Content = append(a.Rules.Content, node.String(catName))

		ruleNodes := make([]*yaml.Node, 0, len(catRules))

		var defaultLevel string

		if c.Defaults.Categories != nil {
			if catDefault, ok := c.Defaults.Categories[catName]; ok {
				defaultLevel = catDefault.Level
				ruleNodes = append(ruleNodes, node.String("default"), node.LevelMapping(defaultLevel))
			}
		}

		for _, ruleName := range outil.KeysSorted(catRules) {
			ruleConf := catRules[ruleName]

			preAlloc := 2 + len(ruleConf.Extra)*2
			if ruleConf.Ignore != nil {
				preAlloc += 2
			}

			confNodes := append(make([]*yaml.Node, 0, preAlloc), node.Level(cmp.Or(ruleConf.Level, defaultLevel))...)

			if ruleConf.Ignore != nil && len(ruleConf.Ignore.Files) > 0 {
				confNodes = append(confNodes,
					node.String("ignore"),
					node.Mapping(node.String("files"), node.ArrayOfString(ruleConf.Ignore.Files)),
				)
			}

			for _, key := range outil.KeysSorted(ruleConf.Extra) {
				if key != "level" && key != "ignore" {
					value := ruleConf.Extra[key]

					attr := &yaml.Node{}
					if err := attr.Encode(value); err != nil {
						return nil, err
					}

					confNodes = append(confNodes, node.String(key), attr)
				}
			}

			ruleNodes = append(ruleNodes, node.String(ruleName), node.Mapping(confNodes...))
		}

		a.Rules.Content = append(a.Rules.Content, node.Mapping(ruleNodes...))
	}

	return a, nil
}

func (c *Config) UnmarshalYAML(value *yaml.Node) (err error) {
	var result unmarshalIntermediary

	if err := value.Load(&result); err != nil {
		return fmt.Errorf("unmarshalling config failed %w", err)
	}

	if err := extractRulesAndDefaults(c, &result); err != nil {
		return fmt.Errorf("extracting rules failed: %w", err)
	}

	c.Ignore = result.Ignore

	capabilitiesFile := result.Capabilities.From.File
	capabilitiesEngine := result.Capabilities.From.Engine
	capabilitiesEngineVersion := result.Capabilities.From.Version
	capabilitiesURL := result.Capabilities.From.URL

	// Capabilities can be specified by an engine+version combo, a local
	// file path, or a URL. These cannot be mixed and matched.
	if capabilitiesURL != "" && capabilitiesFile != "" {
		return errCapsURLFileConflict
	}

	if capabilitiesURL != "" && capabilitiesEngine != "" {
		return errCapsURLEngineConflict
	}

	if capabilitiesURL != "" && capabilitiesEngineVersion != "" {
		return errCapsURLVersionConflict
	}

	if capabilitiesFile != "" && capabilitiesEngine != "" {
		return errCapsFileEngineConflict
	}

	if capabilitiesEngine != "" && capabilitiesEngineVersion == "" {
		// Although regal:///capabilities/{engine} is valid and refers
		// to the latest version for that engine, we'll keep the
		// existing (pre-capabilities.Lookup()) behavior in place and
		// disallow that when using the engine key.
		return errCapsEngineNoVersion
	}

	if capabilitiesEngine != "" {
		version, ok := capabilitiesEngineVersion.(string)
		if !ok {
			return errCapsVersionNotString
		}

		if capabilitiesEngine == capabilitiesEngineOPA && !strings.HasPrefix(version, "v") {
			return errCapsBadVersion
		}

		capabilitiesURL = "regal:///capabilities/" + capabilitiesEngine + "/" + version
	}

	if capabilitiesFile != "" {
		absfp, err := filepath.Abs(capabilitiesFile)
		if err != nil {
			return fmt.Errorf("failed to determine absolute path of %s: %w", capabilitiesFile, err)
		}

		// prepending a / is done here to ensure that windows drive letter paths
		// are parsed as paths and not host:ports in URLs.
		capabilitiesURL = "file://" + outil.WithPrefix(absfp, "/")
	}

	if capabilitiesEngine == "" && capabilitiesFile == "" && capabilitiesURL == "" {
		capabilitiesURL = capabilities.DefaultURL
	}

	noSubBuiltins := len(result.Capabilities.Minus.Builtins) == 0
	noAddBuiltins := len(result.Capabilities.Plus.Builtins) == 0

	if capabilitiesURL == capabilities.DefaultURL && noSubBuiltins && noAddBuiltins {
		c.Capabilities = regalCapsForThisVersion()
	} else {
		opaCaps, err := capabilities.Lookup(context.Background(), capabilitiesURL)
		if err != nil {
			return fmt.Errorf("failed to load capabilities: %w", err)
		}

		c.Capabilities = fromOPACapabilities(opaCaps)
	}

	c.CapabilitiesURL = capabilitiesURL
	c.Project = result.Project

	// remove any builtins referenced in the minus config
	for _, minusBuiltin := range result.Capabilities.Minus.Builtins {
		delete(c.Capabilities.Builtins, minusBuiltin.Name)
	}

	// add any builtins referenced in the plus config
	for _, plusBuiltin := range result.Capabilities.Plus.Builtins {
		c.Capabilities.Builtins[plusBuiltin.Name] = fromOPABuiltin(plusBuiltin)
	}

	if result.Features != nil {
		c.Features = &Features{Remote: &RemoteFeatures{CheckVersion: result.Features.Remote.CheckVersion}}
	}

	return nil
}

func (c Capabilities) MarshalYAML() (any, error) {
	builtins := &yaml.Node{Kind: yaml.MappingNode, Content: make([]*yaml.Node, 0, len(c.Builtins)*2)}
	for k, v := range c.Builtins {
		builtins.Content = append(builtins.Content, node.String(k), node.Mapping(node.String("decl"),
			node.Mapping(
				node.String("result"), node.String(v.Decl.Result),
				node.String("args"), node.ArrayOfString(v.Decl.Args),
			),
		))
	}

	return node.Mapping(
		node.String("builtins"), builtins,
		node.String("future_keywords"), node.ArrayOfString(c.FutureKeywords),
		node.String("features"), node.ArrayOfString(c.Features),
	), nil
}

func (r Rule) MarshalJSONTo(enc *jsontext.Encoder) error {
	enc.WriteToken(jsontext.BeginObject)
	write.StringField(enc, keyLevel, r.Level)

	if r.Ignore != nil && len(r.Ignore.Files) > 0 {
		write.String(enc, "ignore")
		enc.WriteToken(jsontext.BeginObject)
		write.ArrayOfStringField(enc, "files", r.Ignore.Files)
		enc.WriteToken(jsontext.EndObject)
	}

	for key, val := range r.Extra {
		if key != keyIgnore && key != keyLevel {
			_ = write.Field(enc, key, val)
		}
	}

	return enc.WriteToken(jsontext.EndObject)
}

func (r *Rule) UnmarshalYAML(value *yaml.Node) (err error) {
	return unmarshalMap(r, value, func(r *Rule, key string, node *yaml.Node) error {
		switch key {
		case keyLevel:
			r.Level = node.Value
		case keyIgnore:
			if node.Kind == yaml.MappingNode {
				if r.Ignore == nil {
					r.Ignore = &Ignore{}
				}

				_ = unmarshalMap(r.Ignore, node, func(i *Ignore, key string, node *yaml.Node) error {
					if key == "files" && node.Kind == yaml.SequenceNode {
						i.Files = make([]string, len(node.Content))
						for k, fileNode := range node.Content {
							i.Files[k] = fileNode.Value
						}
					}

					return nil
				})
			}
		default:
			if r.Extra == nil {
				r.Extra = make(map[string]any)
			}

			if key != keyIgnore && key != keyLevel {
				switch node.Value {
				case "true":
					r.Extra[key] = true
				case "false":
					r.Extra[key] = false
				default:
					var extra any
					if err = node.Load(&extra); err == nil {
						r.Extra[key] = extra
					}
				}
			}
		}

		return err
	})
}

func (r *Rule) UnmarshalJSONFrom(dec *jsontext.Decoder) error {
	return read.Object(dec, func(dec *jsontext.Decoder, key string) (err error) {
		switch key {
		case keyLevel:
			r.Level, err = read.String(dec)
		case keyIgnore:
			if r.Ignore == nil {
				r.Ignore = &Ignore{}
			}

			err = json.UnmarshalDecode(dec, r.Ignore)
		default:
			if r.Extra == nil {
				r.Extra = make(map[string]any)
			}

			var val any

			err = json.UnmarshalDecode(dec, &val)
			r.Extra[key] = val
		}

		return err
	})
}

func (r *Root) UnmarshalYAML(value *yaml.Node) error {
	// A project root can either be provided as a string or an object. If it's a
	// string, use it to set the Path field of the Root struct (and no version).
	switch value.Kind { //nolint:exhaustive
	case yaml.ScalarNode:
		r.Path = value.Value
	case yaml.MappingNode:
		_ = unmarshalMap(r, value, func(r *Root, key string, node *yaml.Node) error {
			switch key {
			case "path":
				r.Path = node.Value
			case "rego-version":
				if v, ok := outil.Atoi(node.Value); ok {
					r.RegoVersion = &v
				}
			}

			return nil
		})
	}

	return nil
}

func (e ExtraAttributes) MarshalJSONTo(enc *jsontext.Encoder) error {
	return write.Map(enc, e)
}

// extractRulesAndDefaults is a helper to load rules and defaults from the raw config data.
func extractRulesAndDefaults(config *Config, result *unmarshalIntermediary) error {
	// in order to support wildcard 'default' configs, we
	// have some hooks in this unmarshalling process to load these.
	config.Rules = make(map[string]Category, 8)
	config.Defaults = Defaults{Categories: make(map[string]Default, 8)}

	var currCategory, currRule string

	for _, node := range result.Rules.Content {
		if node.Kind == yaml.ScalarNode {
			currCategory = node.Value
			if node.Value != "default" {
				config.Rules[currCategory] = make(Category, 24)
			}
		} else {
			if currCategory == "default" {
				if len(node.Content) == 2 {
					config.Defaults.Global = Default{Level: node.Content[1].Value}
				}

				continue
			}

			ruleNodes := node.Content
			for _, ruleNode := range ruleNodes {
				switch {
				case ruleNode.Kind == yaml.ScalarNode:
					currRule = ruleNode.Value
				case currRule == "default":
					if len(ruleNode.Content) == 2 {
						config.Defaults.Categories[currCategory] = Default{Level: ruleNode.Content[1].Value}
					}
				default:
					rule := Rule{}
					if err := (&rule).UnmarshalYAML(ruleNode); err != nil {
						return err
					}

					config.Rules[currCategory][currRule] = rule
				}
			}
		}
	}

	return nil
}

func unmarshalMap[T any](target *T, node *yaml.Node, fn func(*T, string, *yaml.Node) error) error {
	if node.Kind != yaml.MappingNode {
		return nil
	}

	var key string

	for i, curr := range node.Content {
		if curr.Kind == yaml.ScalarNode && i%2 == 0 {
			key = curr.Value
		} else if err := fn(target, key, curr); err != nil {
			return err
		}
	}

	return nil
}
