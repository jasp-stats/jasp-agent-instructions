---
name: test-in-jasp
description: >
  Run or check a JASP module in the real JASP Desktop over its JSON-RPC
  interface. Use when jaspTools cannot answer the question (how the QML form
  behaves, which column types and options reach R, what is kept between runs, a
  bug a user reports from JASP) or when the user asks to try something in JASP.
---

# Test in JASP

JASP 0.98 and later can be controlled over JSON-RPC 2.0, directly or with its
MCP server: load data, create an analysis, set its options, read its results.
Use jaspTools for ordinary development and for tests. Use JASP when the answer
depends on the real application.

Look under *This Computer* at the end of `.agents/AGENTS.md` for the JASP to use:

| JASP | What you can do with it |
|------|-------------------------|
| Development build | Everything below by yourself, in an instance of your own |
| Release | The same, but a person has to load your version of the module |

If no development build is there and you need one, ask the user. They can
download the newest [nightly](https://static.jasp-stats.org/Nightlies/), or have
you build JASP from source, which takes many gigabytes and up to hours the first
time. Build only when they ask for it, and follow `jasp-build-guide-*.md` for their
system in the [development docs](https://github.com/jasp-stats/jasp-desktop/tree/development/Docs/development).
Then offer to add its path to the file named under *This Computer*.

## 1) Whose JASP is it?

Every call acts on one running JASP, with the data and analyses open in it.
There is no undo, and releases up to 0.99 have no call that removes an analysis.

**Best: an instance of your own.** Development builds accept `--rpcPort=<free port>`,
which switches RPC on for that session. Give the process a profile of its own,
because JASP otherwise shares settings, the developer module and autosaves with
the user's JASP: on Windows set `APPDATA`, `LOCALAPPDATA` and `USERPROFILE` to a
scratch folder, on Linux `HOME`, `XDG_CONFIG_HOME` and `XDG_DATA_HOME`. On macOS
this does not separate the settings, so treat it as the user's JASP. Note the
process id, check that this process listens on the port, and at the end stop
only this process.

**Otherwise: the user's JASP**, if they asked for it or agree. First look, with
read-only calls (`ping`, `data_info`, `analyses_list`, `modules_list`). Then tell
the user what is open and what you want to do, and wait for a yes before the
first call that changes anything. The data and results you see may be
confidential. Never close or kill it, and never end all JASP processes at once.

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
`module_uninstallDeveloper`, `analysis_remove`, `analysis_setFilter` and
`data_close`, releases up to 0.99 do not. If the MCP server of jasp-stats/jasp-mcp is configured, its
`jasp_<method>` tools are the same calls. Keep `timeoutMs` below 60000 there,
because it stops waiting after 60 seconds.

Send one call at a time. While one is running, every other call, even `ping`, is
refused with error `-32000`.

## 3) Load your version of the module

JASP runs the module that is installed in JASP, not your working tree.

1. Install the module into an R library that also has its dependencies, with the
   R version that JASP uses: `reinstallModule()`, after the preamble, installs it
   into the project library, `.libPaths()[1]`.
2. Load it from there. This replaces the developer module that is loaded, and
   can remove the analyses of that module. It also uninstalls the version of
   this module that the user installed in JASP, if there is one, and changes the
   settings under *Preferences > Advanced*. Unloading brings none of this back.
   In the user's JASP, say so before you ask.
   - Development build: switch on *Preferences > Advanced > Developer mode*, then
     call `module_installDeveloper` with
     `{"libPath": "<absolute library path>", "moduleName": "<module>"}` and read
     the `warnings` it returns.
   - Release: ask the user to switch on *Developer mode* and *Enable renv mode*
     under *Preferences > Advanced*, to enter *Project library* and *Module name*
     there, and to choose *Install Developer Module* in the modules menu (+).
3. Repeat both steps after every change to the code. Remove the module's
   analyses first: reloading a module with open analyses can crash JASP.

Then check that JASP has your version. `modules_list` titles a developer module
`Dev: ...`. A changed `info` text of a QML control shows up in the answer to
`analysis_create`, at `optionMeta.<option>.description`.

## 4) Run

| Step | Call |
|------|------|
| Load data, before you create an analysis | `data_load` with `{"path": "<absolute path>", "delimiter": ","}`, then `data_info` for columns and types. If `status` is `accepted` or `running`, first repeat `data_load_status` with `{"jobId": <id>}` until it is done |
| Find the analysis | `modules_list` |
| Create it | `analysis_create` with `{"module": "jaspTTests", "analysis": "TTestIndependentSamples"}` returns `analysisId`, `options` and `optionMeta` |
| Set options and run | `analysis_run` with `{"analysisId": <id>, "options": {...}, "timeoutMs": 45000}` returns tables, plots and errors |
| Wait longer | `analysis_results` with `{"analysisId": <id>, "timeoutMs": 45000}`, as long as the status is `empty` or `running`. Calling `analysis_run` again would start over |

- **Load data only into an empty JASP.** With data open, `data_load` of a `.jasp`
  file (in releases: of any file) opens a second JASP window, never finishes, and
  blocks every later `data_load`, also after that window is closed.
- Send only the options you change. Their names are the QML `name` values, listed
  in `options`. Compare the options in the answer with what you want: a name that
  does not exist is ignored without a message, and some JASP versions set lists
  and drop-downs that you did not send back to their defaults. Send those again.
- A list of column names is enough for a variable option: `"dependent": ["x"]`.
  Where an option allows several column types, choose one with
  `{"value": ["x"], "types": ["ordinal"]}`. A type that the option does not allow
  is replaced without a message. `optionMeta.<option>.allowedTypes` lists them.
- Set the variables in one `analysis_run` and model terms built from them in the
  next.
- Check every answer at three places: the JSON-RPC `error` (the HTTP status is
  always 200), the `status` of the result (`complete`, or `validationError` and
  `fatalError`), and the error messages inside tables and plots.
- An invalid value gives a result with `status` `error` and a `message`. The
  value can stay set, so read the options with `get_analyses_state`
  `{"analysisIds": [<id>]}` and correct it before you go on.
- Error `-32001` means that the user changed something. Read the state in
  `error.data`. Repeat the call only if it still makes sense, otherwise ask.
- Plots arrive as long base64 texts. Do not print them.

## 5) Finish

- Your own instance: stop it, and check that its `JASPEngine` processes are gone
  too.
- The user's JASP: with their yes, remove your analyses (`analysis_remove`) and
  unload the developer module (`module_uninstallDeveloper`, which can remove all
  analyses of that module) where these calls exist. List what is still open.
- Report the JASP version, how the module was loaded, the options you set and
  what came back. RPC does not show how the form looks: ask the user to look and
  give the exact steps.
