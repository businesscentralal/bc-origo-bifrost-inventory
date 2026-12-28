# Test session recovery

```powershell
./tools/Test-BifrostPipeline.ps1
./tools/Test-SharedAlpacaContainer.ps1
# Also exercise the adapter against the genuine helper source:
./tools/Test-ClientServicesResume.ps1 -HelperSourcePath <BcContainerHelper-6.1.21>/AppHandling/PsTestFunctions.ps1
```

The AL-Go hook runs one pass with the caller's parameters, including its timeout,
test selection, runner and session renewal policy. It does not introduce isolation
groups or a separate source inventory. Alpaca's existing missing-test guard remains
in place.

Opening the test tool, reading its test list and running codeunits share a budget
of two replacement client sessions. The first session is free; a recovery spends
the budget before opening its replacement, including when that opening fails.
Only recognized transport failures can recover. A recorded test failure, skipped
test, unreadable result or uncertain checkpoint prevents recovery.

The CompilerFolder adapter requires BcContainerHelper **6.1.21** and the normalized
`PsTestFunctions.ps1` SHA256
`401e57cca1e3edfd73448e260747b450a0a1f55d585d90750ba93ac21531ae33`.
It also checks the runner structure before adapting its temporary source. It
restores the original bytes afterward. An unfamiliar version or source fails
closed; updating the helper requires reviewing the adapter and running its tests.

Only complete codeunits advance the durable checkpoint. After a dropped session,
the runner retains completed results and runs the first uncommitted codeunit from
its start, followed by the remaining selection. The checkpoint verifies each
codeunit's method inventory, and final result counts must agree. Exhaustion reports
the observed in-flight codeunit or the last completed and next pending codeunits,
without claiming that an unobserved codeunit started. Genuine partial results and
progress diagnostics remain available on failure.

`Test-ClientServicesOpenRetry.ps1` covers opening failures, classification,
single-pass parameter preservation and a budget shared across opening and listing.
`Test-ClientServicesResume.ps1` covers drops inside and between codeunits, two
recoveries, exhaustion on the third drop, real failures before a drop, missing and
unreadable results, exact selections and counts, source restoration and both XML
formats. These checks use mocks and require no Business Central connection.

The port comes from Orchestrator main's recovery implementation for issue 420 / PR
421. Its isolation groups and source inventory wrapper are excluded. Pull requests
also set `incrementalBuilds.onPull_Request` to `false`, so their product app is built
from their own source. Product code, AL tests, dependencies and AL-Go versions are
unchanged by this port.

For issue 419's CI comparison, the last green main run at the start of this work is
[52173313398](https://github.com/businesscentralal/bc-origo-bifrost-inventory/actions/runs/52173313398),
commit `3e0f22e1521f1cbd939490f8f5cab1d8f9686658`: 102 codeunits and 1,469 tests.
Compare the PR's results with that baseline plus tests merged since it. A green run
without a transport drop needs no extra CI run: the offline tests prove recovery.
