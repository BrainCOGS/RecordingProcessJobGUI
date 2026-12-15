# RecordingProcessJobGUI

A MATLAB GUI (compiled for Windows recording rigs) that registers ephys and
imaging recordings in the automatic pipeline, and launches phy, suite2p and the
IBL atlas through PEP 723 scripts in `PythonScripts/`. MATLAB plus Python via uv.

## Tests

```bash
uv run --isolated --no-project --with phy --with pytest pytest PythonScripts/tests
uv run --no-cache --script tests/test_open_phy_dat_path.py
uv run --no-cache --script tests/test_iblapps_version.py
uv run --no-cache --script tests/test_matlab_export.py
uv run --no-cache --script tests/test_python_pin.py
```

MATLAB tests: `runtests({'tests/TestBuildUvScriptCall.m', 'tests/TestOutputDirMatch.m', 'tests/TestSlackJobFailure.m', 'tests/TestBuildRecordingDatetime.m', 'tests/TestBuildRobocopyCommand.m', 'tests/TestInterpretRobocopyExitCode.m', 'tests/TestTableConn.m', 'tests/TestCancelOpenTransaction.m', 'tests/TestRecordingWithoutSurgery.m', 'tests/TestLoadSchemas.m'})`
with the repo on the path. CI runs Python on ubuntu and windows, because rigs run
Windows and `open_phy.py` handles UNC and long paths.

Lint: `uvx prek run --all-files` (the same as CI's Lint workflow).

## Pins and gotchas

- `datajoint==0.14.10` exactly.
- `.python-version` pins the project venv to 3.14. Without it uv picks the newest
  installed CPython, and on a version `uv.lock` has no wheels for it tries to
  compile pydantic-core and friends, which rigs can't. Bump it only once
  `tests/test_python_pin.py` passes for the new version.
- The launcher scripts (`open_phy.py`, `open_suite2p.py`, `open_ibl_atlas.py`,
  `prepare_ephys_ibl_data.py`) resolve outside `uv.lock`, so they cap
  `requires-python` at `<3.15` for the same reason (h5py, fill-voids, pandas and
  scikit-image have no cp315 wheels). Raise the cap with the pin.
- The vendored MATLAB toolboxes (`mym-mariadbconn/`, `modDataJoint/`, `GHToolbox/`,
  ...) are third-party: no hook touches them, and don't edit them.
- `PythonScripts/dj_local_conf.json` carries a live DB password for the compiled
  build. Don't copy it anywhere or add more secrets.

## Agent workflow

- Bugs: when you fix an error the user reported, first file an agent bug report issue from the user's account (`gh issue create -R BrainCOGS/RecordingProcessJobGUI`, template `.github/ISSUE_TEMPLATE/agent_bug_report.md`). Put the error exactly as the user pasted it under **Reported error**; don't ask for or invent a Slack link. Then fix it with the `bugfix-from-slack` skill (`.claude/skills/bugfix-from-slack/`, vendored from [agent-tooling](https://github.com/BrainCOGS/agent-tooling)); the PR says `Fixes #<issue>`. Commits, pushes, issues and PRs all go through the user's account.
- Commits end with one `Assisted-by: <Harness>:<model>` trailer per agent, e.g. `Assisted-by: ClaudeCode:claude-opus-5-5`. No AI co-authors, and no `Generated with` lines.
- PRs target `main` on `BrainCOGS/RecordingProcessJobGUI`, opened from the user's own account.
