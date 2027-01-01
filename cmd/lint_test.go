package cmd

import (
	"errors"
	"testing"

	"github.com/owenrumney/go-sarif/v2/sarif"

	"github.com/open-policy-agent/regal/internal/test/must"
)

func TestFormatErrorSarif(t *testing.T) {
	t.Parallel()

	err := errors.New("p.rego:3: rego_parse_error: unexpected token \"}\"")
	output := formatError(formatSarif, err)
	rep := must.Return(sarif.FromBytes([]byte(output.Error())))(t)

	must.Equal(t, 1, len(rep.Runs))
	must.Equal(t, "2.1.0", rep.Version)
	run := rep.Runs[0]
	must.Equal(t, "Regal", run.Tool.Driver.Name)
	must.Equal(t, false, run.Results == nil)
	must.Equal(t, 0, len(run.Results))
	must.Equal(t, 1, len(run.Invocations))
	invocation := run.Invocations[0]
	must.NotEqual(t, nil, invocation.ExecutionSuccessful)
	must.Equal(t, false, *invocation.ExecutionSuccessful)
	must.Equal(t, 1, len(invocation.ToolExecutionNotifications))
	notification := invocation.ToolExecutionNotifications[0]
	must.Equal(t, "error", notification.Level)
	must.NotEqual(t, nil, notification.Message)
	must.NotEqual(t, nil, notification.Message.Text)
	must.Equal(t, err.Error(), *notification.Message.Text)
}
