---
name: table-driven-test
description: Go table-driven test conventions. One table-driven test per concern, success case first with success/failure labels, params and want readable per case, inline map in for loop, and modifyFunc pattern for test data.
---

# Table-Driven Test Conventions

## One table-driven test per concern

Write every test as a table. Split tests by concern, not by success and failure: name each test `Test{Type}_{Method}_{Concern}` (`TestClient_Do_RedactsURL`, `TestClient_Do_KeepsErrorCause`), so the function name says what is being checked and the cases say under which inputs.

## Params and want per case

Each case holds only the inputs (params) and the expected result (`want`). A reader should understand a case from those fields alone, without reading the test body.

- When several values are checked, gather them into a small result struct and compare it in one `cmp.Diff`, instead of a chain of `if` checks.
- For errors, compare the whole `err.Error()` string as `wantErr` (`""` for no error), not `strings.Contains`. The full text shows exactly what the error says, including what must not be in it.
- Put shared setup (servers, closed addresses) in helpers outside the table, and let a helper return the values to compare (for example status and error), without asserting success or failure itself, so success and failure cases can share one table.

## Success case first, labeled success or failure

Start every table with a success case, even in a test about failures: it shows the baseline that the failure cases differ from. Prefix each case name with `success: ` or `failure: ` so it is clear which kind each case is.

Combined with the modifyFunc pattern (below), the default value is the success input, and each failure case changes only the part it is about.

```go
func TestClient_Do_RedactsURL(t *testing.T) {
    t.Parallel()

    srvAddr := newTestServer(t).Listener.Addr().String()
    addr := closedAddr(t)
    refused := `Get "http://` + addr + `": dial tcp ` + addr + `: connect: connection refused`

    for name, tt := range map[string]struct {
        rawURL  string
        wantErr string
    }{
        "success: no error to redact": {
            rawURL: newTestURL(srvAddr, func(u *url.URL) {
                u.RawQuery = "token=query-secret"
            }),
            wantErr: "",
        },
        "failure: query is dropped": {
            rawURL: newTestURL(srvAddr, func(u *url.URL) {
                u.Host = addr
                u.RawQuery = "token=query-secret"
            }),
            wantErr: refused,
        },
        "failure: path is dropped": {
            rawURL: newTestURL(srvAddr, func(u *url.URL) {
                u.Host = addr
                u.Path = "/services/path-secret"
            }),
            wantErr: refused,
        },
    } {
        t.Run(name, func(t *testing.T) {
            t.Parallel()

            _, err := doRequest(t, t.Context(), tt.rawURL)

            if diff := cmp.Diff(tt.wantErr, errorString(err)); diff != "" {
                t.Errorf("Do() error mismatch (-want +got):\n%s", diff)
            }
        })
    }
}

func newTestURL(host string, modifyFunc func(*url.URL)) string {
    u := &url.URL{Scheme: "http", Host: host, Path: "/teapot"}
    if modifyFunc != nil {
        modifyFunc(u)
    }
    return u.String()
}
```

A test that only checks success (`TestClient_Do_ReturnsResponse`) still labels its cases `success: `.

## Inline map in for loop

Do not define `tests` variable separately. Expand the map directly in the `for` statement.

```go
// Good: Inline map
for name, tt := range map[string]struct {
    input string
    want  int
}{
    "success: foo": {input: "foo", want: 1},
    "success: bar": {input: "bar", want: 2},
} {
    t.Run(name, func(t *testing.T) {
        // ...
    })
}

// Bad: Separate variable
tests := map[string]struct {
    input string
    want  int
}{
    "success: foo": {input: "foo", want: 1},
    "success: bar": {input: "bar", want: 2},
}
for name, tt := range tests {
    // ...
}
```

## modifyFunc pattern for test data

Use `modifyFunc` pattern to make test case differences explicit. Define helper functions that create default values and allow modifications.

```go
func TestSomething(t *testing.T) {
    newTestBonus := func(modifyFunc func(*Bonus)) *Bonus {
        bonus := &Bonus{
            ID:        "default-id",
            CustomerID: "default-customer",
            StartTime:  time.Date(2026, 1, 1, 0, 0, 0, 0, time.UTC),
        }
        if modifyFunc != nil {
            modifyFunc(bonus)
        }
        return bonus
    }

    newTestDays := func(modifyFunc func([]*Day)) []*Day {
        days := []*Day{
            {Number: 1, Status: StatusNotAchieved},
            {Number: 2, Status: StatusNotAchieved},
            {Number: 3, Status: StatusNotAchieved},
        }
        if modifyFunc != nil {
            modifyFunc(days)
        }
        return days
    }

    for name, tt := range map[string]struct {
        bonus   *Bonus
        want    []*Day
        wantErr bool
    }{
        "success: default bonus": {
            bonus: newTestBonus(nil),
            want: newTestDays(func(days []*Day) {
                days[0].Status = StatusReceivable
            }),
        },
        "success: modified bonus": {
            bonus: newTestBonus(func(b *Bonus) {
                b.ID = "custom-id"
            }),
            want: newTestDays(func(days []*Day) {
                days[0].Status = StatusReceived
                days[1].Status = StatusReceivable
            }),
        },
        "failure: invalid bonus ID": {
            bonus: newTestBonus(func(b *Bonus) {
                b.ID = "invalid"
            }),
            wantErr: true,
        },
    } {
        t.Run(name, func(t *testing.T) {
            // ...
        })
    }
}
```

## When NOT to use modifyFunc pattern

If the test data value is essential to the test's intention (e.g., specific timestamps for time-based tests), define it directly instead of using modifyFunc.

```go
// Good: Time is the essence of the test, define directly
for name, tt := range map[string]struct {
    receiveTime time.Time
    now         time.Time
    want        bool
}{
    "success: received today returns true": {
        receiveTime: time.Date(2026, 1, 27, 8, 0, 0, 0, jst),
        now:         time.Date(2026, 1, 27, 10, 0, 0, 0, jst),
        want:        true,
    },
    "success: received yesterday returns false": {
        receiveTime: time.Date(2026, 1, 26, 15, 0, 0, 0, jst),
        now:         time.Date(2026, 1, 27, 10, 0, 0, 0, jst),
        want:        false,
    },
} {
    // ...
}
```
