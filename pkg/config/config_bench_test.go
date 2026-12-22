package config_test

import (
	"bytes"
	"os"
	"testing"

	"go.yaml.in/yaml/v4"

	"github.com/open-policy-agent/regal/internal/test/must"
	"github.com/open-policy-agent/regal/internal/testutil"
	"github.com/open-policy-agent/regal/pkg/config"
)

// 1238809 ns/op	 3853793 B/op	   13599 allocs/op // JSON roundtrip
// _847580 ns/op	 3598289 B/op	    4278 allocs/op // *yaml.Node encoding Rules directly
func BenchmarkMarshalYAMLDefaultConfig(b *testing.B) {
	defaultConf := must.Return(os.ReadFile("../../bundle/regal/config/provided/data.yaml"))(b)

	var decoded config.Config
	if err := yaml.Load(defaultConf, &decoded); err != nil {
		b.Fatal(err)
	}

	for b.Loop() {
		_ = must.Return(yaml.Dump(decoded))(b)
	}
}

// 160762 ns/op	  158093 B/op	    2501 allocs/op
func BenchmarkUnmarshalYAMLDefaultConfig(b *testing.B) {
	defaultConf := must.Return(os.ReadFile("../../bundle/regal/config/provided/data.yaml"))(b)

	for b.Loop() {
		var decoded config.Config
		if err := yaml.Load(defaultConf, &decoded); err != nil {
			b.Fatal(err)
		}
	}
}

// Only serves to demonstrate that using NewLoader over
// yaml.Load is pointless for single-document YAML, and
// even more so considering the reader can't be reused.
//
// 160450 ns/op	  157893 B/op	    2500 allocs/op
func BenchmarkUnmarshalYAMLNewLoader(b *testing.B) {
	cfg := bytes.NewReader(must.Return(os.ReadFile("../../bundle/regal/config/provided/data.yaml"))(b))

	for b.Loop() {
		_, _ = cfg.Seek(0, 0) // Reset the reader to the beginning
		ldr := must.Return(yaml.NewLoader(cfg, yaml.WithSingleDocument()))(b)

		var decoded config.Config
		if err := ldr.Load(&decoded); err != nil {
			b.Fatal(err)
		}
	}
}

// 13758 ns/op	   21609 B/op	     243 allocs/op
func BenchmarkUnmarshalVariedConfig(b *testing.B) {
	bs := []byte(`
rules:
  default:
    level: ignore
  bugs:
    default:
      level: error
    constant-condition:
      level: ignore
  testing:
    print-or-trace-call:
      level: error
project:
  rego-version: 0
  roots:
    - foo/bar
    - baz
    - path: bar/baz
    - path: v1
      rego-version: 1`)

	for b.Loop() {
		_ = testutil.MustUnmarshalYAML[config.Config](b, bs)
	}
}

func BenchmarkWithDefaultsFromBundle(b *testing.B) {
	b.Run("MergedWithDefaults", func(b *testing.B) {
		var userConfig *config.Config
		for b.Loop() {
			_ = userConfig.WithRegalDefaults()
		}
	})

	b.Run("MergedWithDefaults empty user config", func(b *testing.B) {
		userConfig := &config.Config{}
		for b.Loop() {
			_ = userConfig.WithRegalDefaults()
		}
	})

	b.Run("MergedWithDefaults with global defaults", func(b *testing.B) {
		userConfig := &config.Config{Defaults: config.Defaults{Global: config.Default{Level: "ignore"}}}
		for b.Loop() {
			_ = userConfig.WithRegalDefaults()
		}
	})
}
