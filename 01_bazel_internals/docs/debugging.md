# Debugging Bazel builds

Run these commands from `01_bazel_internals`. Use `bazelisk` in place of `bazel` if that is how you launch the pinned Bazel version.

## Follow the build through three graphs

| Command | Question it answers |
| --- | --- |
| `query` | Which BUILD targets depend on one another? |
| `cquery` | Which configured instances of those targets exist in this build? |
| `aquery` | What actions did analysis register, and which artifacts connect them? |

### 1. Find the target dependency path

```sh
bazel query 'somepath(//:cpp_build_variants, //:country)' --output=label
```

The path goes through the C++ CLI, its header library, and `//:generate_cpp_user`, then follows the schema edges `user → address → country`. The schema aspect in the [README](../README.md) reports the direct schema edges. `SchemeInfo` carries the transitive file set, which by itself loses information about which target introduced each edge.

### 2. Identify the debug and optimized configurations

```sh
bazel cquery 'filter("cpp_cli$", deps(//:cpp_build_variants))'
bazel config e1e6329 | grep '^ *compilation_mode:'
bazel config 7e2fa55 | grep '^ *compilation_mode:'
bazel cquery 'filter("cpp_cli$", deps(//:cpp_build_variants))' --output=files
```

Querying just `//:cpp_build_variants` shows the wrapper once. The split is on its dependency edge to `//sources:cpp_cli`, so querying the dependencies shows the CLI twice. In the observed run, `e1e6329` was `dbg` and `7e2fa55` was `opt`. Substitute the IDs from your own run and inspect them in the same workspace while Bazel still has those configurations loaded. The file paths also distinguish the branches with `darwin_arm64-dbg` and `darwin_arm64-opt`.

Both observed branches had `host_compilation_mode: opt`. The split changes only the target's `compilation_mode`. The generator is a build tool reached through `cfg = "exec"`, and its executable appeared under an `opt-exec` path.

### 3. Trace the generated header into compilation

```sh
bazel aquery 'outputs(".*/Country[.]h$", deps(//:cpp_build_variants))'
bazel aquery 'inputs(".*/Country[.]h$", mnemonic("CppCompile", deps(//:cpp_build_variants)))'
bazel aquery 'outputs(".*/darwin_arm64-opt/.*Country[.]h$", deps(//:cpp_build_variants))'
bazel aquery 'inputs(".*/darwin_arm64-opt/.*Country[.]h$", mnemonic("CppCompile", deps(//:cpp_build_variants)))'
```

The regex is matched against the artifact path. For example, an optimized generation action declares `bazel-out/darwin_arm64-opt/bin/cpp/Country.h` as an output. Match that full path against the compile action's inputs. Swap `opt` for `dbg` to inspect the other branch. These filters select artifacts by path. The printed `Configuration:` field is separate.

The generation action reads `Country.json`. The C++ compile action can list `Country.h` as a declared input through the library's `hdrs` even though `main.cc` directly includes only `User.h`. A declared input in `aquery` is evidence about the action graph. To see which actions ran, check the build log.

## Compare the graph with a real rebuild

```sh
bazel build //:cpp_build_variants --subcommands
# Edit a field in schemas/Country.json so the generated header changes.
bazel build //:cpp_build_variants --subcommands
```

Predict which generation actions will run and check the log. Each action reads one schema, so an edit to `Country.json` should rerun the Country generation in each configuration and leave User and Address generation reusable. Check the compile subcommands separately, especially when the changed header is declared but unused by the source being compiled. During the earlier Swift and C++ verification, a Country edit reran only `Country.h` and `Country.swift` among the generation actions.

An action can appear in `aquery` on an unchanged build while producing no subcommand because Bazel reused its result. An edited input can also rerun generation while producing identical bytes, allowing downstream actions to reuse their results if their other inputs are unchanged.

## Common debugging traps

- **Stale file in the checkout.** Check the artifact path from `aquery` or the build output. In this lab, an old root-level `User.swift` looked stale while Bazel's generated copy already contained the new declarations. Editing the Python generator reran generation without cleaning because the tool's runfiles declare `generator.py` as an input.
- **Home directory inside a sandbox.** `pwd` identifies the action's working directory. On macOS, the sandboxed Bash action still resolved `~` to the host user's home even after `HOME` was unset. Whether it can read a particular file depends on the sandbox. Pass configuration files explicitly and declare them as action inputs.
- **Cache layers.** `bazel shutdown` clears the server's in-memory state while preserving local outputs and the persistent action cache. `bazel clean` removes local build outputs and the local action cache. `bazel clean --expunge` removes the entire output base and stops the server. Separately configured disk or remote caches can still provide results.

[Bazel query](https://bazel.build/query/language) · [Configured query](https://bazel.build/query/cquery) · [Action graph query](https://bazel.build/query/aquery)
