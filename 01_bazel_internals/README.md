# Bazel Internals

A hands-on Bazel cheat sheet for build systems used in iOS development. This lab generates Swift models and C++ headers from JSON schemas, then builds macOS command-line consumers. It covers Starlark rules and providers, transitive dependencies, aspects, incremental builds, and split transitions.

Use Bazelisk on macOS with the Apple development tools installed. Run these commands from this directory. The Bazel version is pinned in `.bazelversion`.

| Command | What it shows |
| --- | --- |
| `bazelisk run //sources:swift_cli` | Generate Swift models and consume them through a Swift library. |
| `bazelisk run //sources:cpp_cli` | Generate C++ headers and consume them through a header-only library. |
| `bazelisk aquery //:generate_swift_user` | Inspect generation actions and their declared inputs and outputs. |
| `bazelisk build //:cpp_build_variants` | Build the C++ CLI in both debug and optimized configurations. |

See [Debugging Bazel builds](docs/debugging.md) for a walkthrough of the target, configured target, and action graphs.

To audit the schema dependency graph:

```sh
bazelisk build //:user \
  --aspects=//rules:scheme_library.bzl%dependency_graph_aspect \
  --output_groups=schema_report
cat bazel-bin/user.schema_deps.txt
```
