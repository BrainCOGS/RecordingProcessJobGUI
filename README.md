# RecordingProcessJobGUI
GUI to register recordings in the automatic pipeline

## Installation

### Installation on a Windows

See the instructions [here](https://braincogs.github.io/software/configure_systems.html#configure-new-recording-system). Ensure that all the information under the "System Configuration" tab is entered correctly otherwise your behavior data may not show up.

### Installation on Mac/Linux

```bash
git clone git@github.com:BrainCOGS/RecordingProcessJobGUI.git --recurse-submodules
```

Then install [uv](https://docs.astral.sh/uv/) once per machine, from a normal
terminal (the app does not install it for you):

```powershell
winget install --id=astral-sh.uv -e
```

On macOS/Linux use `curl -LsSf https://astral.sh/uv/install.sh | sh`. Restart
MATLAB afterwards so it sees the new PATH.

There is no conda environment to build: the app locates uv at startup, and
every python tool it shells out to declares its own dependencies. Without uv
the app still runs, but the python tools are disabled.

- The parameter helpers (`read_params.py`, `upload_params.py`) run against the
  repo's `pyproject.toml`.
- The external GUIs — phy, suite2p and the IBL atlas — are standalone launchers
  in `PythonScripts/` carrying inline [PEP 723](https://peps.python.org/pep-0723/)
  dependency blocks, so uv provisions each one into its own cached environment
  the first time that button is pressed. Expect that first launch to be slow
  while the environment is built; later launches reuse the cache.

If uv cannot be found or installed, the GUI still runs — the parameter helpers
fall back to a MATLAB-only path, and the external GUI buttons report that uv is
missing instead of failing obscurely.

## Tests

The python suites declare their own dependencies inline (PEP 723), so they need
no environment set up first:

```bash
uv run --script tests/test_matlab_export.py
uv run --script tests/test_open_phy_dat_path.py
```

The MATLAB suites are `matlab.unittest` classes and run through `runtests`:

```bash
matlab -batch "addpath(pwd); runtests({'tests/TestBuildUvScriptCall.m','tests/TestOutputDirMatch.m','tests/TestSlackJobFailure.m', 'tests/TestBuildRecordingDatetime.m', 'tests/TestBuildRobocopyCommand.m', 'tests/TestInterpretRobocopyExitCode.m', 'tests/TestTableConn.m', 'tests/TestCancelOpenTransaction.m', 'tests/TestRecordingWithoutSurgery.m', 'tests/TestLoadSchemas.m'})"
```

`tests/test_jsonencodepretty.m` is a plain script with bare asserts rather than
a test class, so `runtests` cannot collect it. Call it by name:

```bash
matlab -batch "addpath(pwd); addpath([pwd filesep 'tests']); test_jsonencodepretty"
```

## Development

Linting and formatting run through [prek](https://github.com/j178/prek) (a
drop-in `pre-commit` replacement). The vendored MATLAB toolboxes and binary
files are excluded; the hooks cover the Python helpers and the repo metadata.

```bash
uv sync
uv tool install prek
prek install            # run the hooks on every commit
prek run --all-files    # or run them by hand
uv run pytest tests
```
