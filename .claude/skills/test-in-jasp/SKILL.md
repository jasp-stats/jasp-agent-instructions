---
name: test-in-jasp
description: >
  Run or check a JASP module in the real JASP Desktop over its JSON-RPC
  interface. Use when jaspTools cannot answer the question (how the QML form
  behaves, which column types and options reach R, what is kept between runs, a
  bug a user reports from JASP) or when the user asks to try something in JASP.
---

# Test in JASP

JASP Desktop can be controlled over JSON-RPC 2.0: load data, create an
analysis, set its options, read its results. Use jaspTools for ordinary
development and for tests. Use JASP when the answer depends on the real
application.

## 1) Whose JASP is it?

Every call acts on one running JASP, with the data and analyses open in it.
There is no undo, and releases have no call that removes an analysis.

**Best: an instance of your own.** Development builds accept `--rpcPort=<free port>`,
which switches RPC on for that session. Give the process a profile of its own,
because JASP otherwise shares settings, the developer module and autosaves with
the user's JASP: on Windows set `APPDATA`, `LOCALAPPDATA` and `USERPROFILE` to a
scratch folder, on Linux `HOME`, `XDG_CONFIG_HOME` and `XDG_DATA_HOME`. Note the
process id, check that this process listens on the port, and at the end stop
only this process.

**Otherwise: the user's JASP.** First look, with read-only calls (`ping`,
`data_info`, `analyses_list`, `modules_list`). Then tell the user what is open
and what you want to do, and wait for a yes before the first call that changes
anything. The data and results you see may be confidential. Never close or kill
it, and never end all JASP processes at once.

## 2) Connect

```bash
curl -sS http://127.0.0.1:48164/rpc -H 'Content-Type: application/json' \
  -d '{"jsonrpc":"2.0","id":1,"method":"ping","params":{}}'
```

This answers `"message": "pong"`, which does not tell you whose JASP it is. No
answer: ask the user to switch on *Preferences > Advanced > Remote control >
Enable JASP-RPC server*. The address and port are shown there.

`rpc_discover` lists the methods of this JASP with their parameters. Check it
before you rely on one: development builds have `module_installDeveloper`,
`module_uninstallDeveloper`, `analysis_remove` and `analysis_setFilter`,
releases may not. If the MCP server of jasp-stats/jasp-mcp is configured, its
`jasp_<method>` tools are the same calls.

Send one call at a time. A second one is refused with error `-32000`.

## 3) Load your version of the module

JASP runs the module that is installed in JASP, not your working tree.

1. Install the module into an R library that also has its dependencies, with the
   R version that JASP uses: `renv::install(".", prompt = FALSE)` installs it
   into the project library, `renv::paths$library()`.
2. Load it from there. This replaces a developer module that is loaded, and
   removes that module's analyses.
   - Development build: switch on *Preferences > Advanced > Developer mode*, then
     call `module_installDeveloper` with
     `{"libPath": "<absolute library path>", "moduleName": "<module>"}` and read
     the `warnings` it returns.
   - Release: ask the user to switch on *Developer mode* and *Enable renv mode*
     under *Preferences > Advanced*, to enter *Project library* and *Module name*
     there, and to choose *Install Developer Module* in the modules menu (+).
3. Repeat both steps after every change to the code.

Then check that JASP has your version: the `optionMeta` returned by
`analysis_create` must show what you changed in the QML file.

## 4) Run

| Step | Call |
|------|------|
| Load data, before you create an analysis | `data_load` with `{"path": "<absolute path>", "delimiter": ","}`, then `data_info` for columns and types |
| Find the analysis | `modules_list` |
| Create it | `analysis_create` with `{"module": "jaspTTests", "analysis": "TTestIndependentSamples"}` returns `analysisId`, `options` and `optionMeta` |
| Set options and run | `analysis_run` with `{"analysisId": <id>, "options": {...}, "timeoutMs": 120000}` returns tables, plots and errors |
| Wait longer | `analysis_results` with `{"analysisId": <id>, "timeoutMs": 120000}`, only if the status was `running`. Calling `analysis_run` again would start over |

- **Load data only into an empty JASP.** With data open, `data_load` of a `.jasp`
  file (in releases: of any file) opens a second JASP window, never finishes, and
  blocks every later `data_load`.
- Send only the options you change. Their names are the QML `name` values.
- Column types belong to the option:
  `"variables": {"value": ["x"], "types": ["ordinal"]}`.
- Set the variables in one `analysis_run` and model terms built from them in the
  next.
- `analysis_run` accepts values that a user cannot type, such as too many
  decimals. `"relaxInputConstraints": false` tests what the form accepts.
- Check every answer at three places: the JSON-RPC `error` (the HTTP status is
  always 200), the `status` of the result, and the error messages inside tables
  and plots. After a refused `analysis_run`, read the options with
  `get_analyses_state` before you go on.
- Error `-32001` means that the user changed something. Read the state in
  `error.data`. Repeat the call only if it still makes sense, otherwise ask.
- Plots arrive as long base64 texts. Do not print them.

## 5) Finish

- Your own instance: stop it.
- The user's JASP: with their yes, remove your analyses (`analysis_remove`) and
  unload the developer module (`module_uninstallDeveloper`) where these calls
  exist. List what is still open.
- Report the JASP version, how the module was loaded, the options you set and
  what came back. RPC does not show how the form looks: ask the user to look and
  give the exact steps.
