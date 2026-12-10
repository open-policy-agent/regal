package dap

import (
	"os"
	"path/filepath"
	"testing"

	godap "github.com/google/go-dap"

	"github.com/open-policy-agent/opa/v1/ast/location"
	"github.com/open-policy-agent/opa/v1/debug"
)

type (
	recordedBreakpoint struct{ loc location.Location }

	recordingSession struct {
		debug.Session

		active  []debug.Breakpoint
		added   int
		removed debug.BreakpointID
	}
)

func (recordedBreakpoint) ID() debug.BreakpointID { return 42 }

func (b recordedBreakpoint) Location() location.Location { return b.loc }

func (s *recordingSession) Breakpoints() ([]debug.Breakpoint, error) { return s.active, nil }

func (s *recordingSession) AddBreakpoint(loc location.Location) (debug.Breakpoint, error) {
	bp := recordedBreakpoint{loc}
	s.active = append(s.active, bp)
	s.added++

	return bp, nil
}

func (s *recordingSession) RemoveBreakpoint(id debug.BreakpointID) (debug.Breakpoint, error) {
	bp := s.active[0]
	s.active = s.active[1:]
	s.removed = id

	return bp, nil
}

func TestSetBreakpointsPhysicalLines(t *testing.T) {
	t.Parallel()

	path := filepath.Join(t.TempDir(), "policy.rego")

	if err := os.WriteFile(path, []byte("package test\r\n\r\nallow := true\r\n \t\r\n"), 0o600); err != nil {
		t.Fatal(err)
	}

	session := &recordingSession{}
	s := state{session: session}
	req := &godap.SetBreakpointsRequest{}
	req.Arguments.Source = godap.Source{Path: path}
	req.Arguments.Breakpoints = []godap.SourceBreakpoint{{Line: 2}, {Line: 3}, {Line: 4}, {Line: 5}}

	resp, err := s.setBreakpoints(req)
	if err != nil {
		t.Fatal(err)
	}

	if len(resp.Body.Breakpoints) != 4 {
		t.Fatalf("breakpoints: %+v", resp.Body.Breakpoints)
	}

	for i, bp := range resp.Body.Breakpoints {
		line := req.Arguments.Breakpoints[i].Line
		if bp.Line != line || bp.Source == nil || bp.Source.Path != path || bp.Verified != (line == 3) {
			t.Fatalf("row %d: %+v", line, bp)
		}

		if line == 3 && bp.Id != 42 || line != 3 && (bp.Message == "" || bp.Id != 0) {
			t.Fatalf("row %d: %+v", line, bp)
		}
	}

	if session.added != 1 || session.active[0].Location().Row != 3 {
		t.Fatalf("registered: %+v", session.active)
	}

	req.Arguments.Breakpoints = req.Arguments.Breakpoints[:1]

	if _, err := s.setBreakpoints(req); err != nil {
		t.Fatal(err)
	}

	if session.removed != 42 || session.added != 1 || len(session.active) != 0 {
		t.Fatalf("replacement session: %+v", session)
	}
}
