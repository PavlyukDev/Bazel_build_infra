# Debugging Bazel remote execution from macOS to Linux

This walkthrough follows the lab from remote caching to running a Python schema generator on a Linux ARM64 Buildbarn worker. The Bazel client runs on macOS, and Docker Desktop runs the Linux worker and runner. The [lab README](README.md) has the Compose setup and the original smoke-test commands.

## Establish a baseline with the cache and a shell action

We started with Buildbarn storage and ran actions locally. A build from a fresh Bazel output base reported a remote cache hit, proving that it could retrieve a result from Buildbarn after losing access to the first build's local outputs.

We then enabled the scheduler and hardlinking worker. The `//:test_integration` shell action ran on the worker and produced `greetings.txt`. With remote cache reads disabled and the worker stopped, the action waited at `[Sched]`. Restarting the worker restored execution. With cache reads enabled and the worker stopped again, a fresh build reported `1 remote cache hit`.

The Action Cache maps an action digest to a result record with output paths and content digests. Buildbarn's CAS stores the input and output bytes by digest. A worker reconstructs its input directory from CAS, runs the action, and uploads its outputs. A cache hit can serve the result and output bytes while the workers are offline. [Remote Execution API](https://github.com/bazelbuild/remote-apis/blob/main/build/bazel/remote/execution/v2/remote_execution.proto)

## Read the failure at the right layer

| Symptom | What we found |
| --- | --- |
| `Connection refused: /127.0.0.1:8980` | Bazel could not connect to the frontend. Check the frontend container and the published port. |
| `lookup storage-1 ... no such host` | The frontend answered, but could not resolve a storage shard on the Compose network. An older shard log also showed a missing `/storage-cs/persistent_state` directory. Check current container status and the storage mounts. |
| `Exec format error` for the generator's `python3` | The action reached the Linux worker with a macOS ARM64 Mach-O interpreter. The remote executor address and worker properties routed the action. The Bazel execution platform still determined which interpreter was sent. |
| `No matching toolchains found` for `@@bazel_tools//third_party/ijar:zipper` | After selecting Linux for execution, Bazel needed a compatible C++ toolchain during analysis. This failure occurs before any worker runs the generator. |

## Why a Python target introduced a C++ toolchain requirement

The generator is a `py_binary`. In the version used by this lab, `rules_python` declares a ZIP packaging action and an implicit `_zipper` dependency configured with `cfg = "exec"`.

```text
//tools:generator (py_binary)
  -> rules_python's _zipper dependency
  -> @bazel_tools//tools/zip:zipper
  -> @bazel_tools//third_party/ijar:zipper (cc_binary on the source-build branch)
```

Bazel's `zipper` wrapper uses its bundled executable when the configured platform matches the Bazel client's host OS and CPU. For a macOS client configuring the helper for Linux ARM64, it selects the C++ source target. Bazel must resolve a C++ toolchain for that dependency during analysis, even on a build that never executes the ZIP packaging action. Python 3.10 itself remains a downloaded runtime.

Bazel issue #32316 reproduces the same analysis failure on Bazel 9.3.0 with a macOS client and a Linux x86-64 execution platform. The report reproduced it with remote endpoints disabled and describes a prototype for selecting a non-host prebuilt `zipper`. [Bazel issue #32316](https://github.com/bazelbuild/bazel/issues/32316)

## How the working configuration fits together

| Configuration or toolchain | What it controls |
| --- | --- |
| Default local build | Bazel uses the macOS generator registration and selects the managed macOS Python runtime. |
| `--config=rbe` | The named config adds the Linux ARM64 execution platform, connects to the Buildbarn frontend, and supplies the instance name and pinned runner image properties. Generated headers can still appear under a macOS target output path. |
| Generator toolchains | The macOS and Linux registrations both wrap `//tools:generator`. The Linux registration constrains the execution OS and CPU and leaves the target OS open. The rule retrieves the tool via `ctx.toolchains` and binds its action to that toolchain. |
| Python toolchain | `MODULE.bazel` pins Python 3.10. `rules_python` selects the macOS or Linux build of that runtime for the configured generator. The Linux runfiles contained an ARM64 ELF interpreter. |
| Linux C++ toolchain | The registered toolchain matches Linux ARM64 for both execution and target. Its paths refer to GCC 11 and headers already installed in the pinned runner image. Bazel can resolve the native helper without shipping a second compiler. |

The runner image supplies the shared Linux environment and GCC. Bazel supplies action-specific inputs, including the generator and its managed Python runtime, through CAS. The matching image property routes the action to the intended worker pool. See the [RBE config](../01_bazel_internals/.bazelrc), [execution platform and generator registrations](../01_bazel_internals/BUILD.bazel), [module registration](../01_bazel_internals/MODULE.bazel), and [C++ toolchain](../01_bazel_internals/rules/BUILD.bazel).

## Repeat the verified checks

Run from `01_bazel_internals` with Bazel 9.3.0 and Buildbarn running:

```sh
bazel --output_base="$(mktemp -d)" build //:generate_cpp_user

bazel --output_base="$(mktemp -d)" build --config=rbe \
  --noremote_accept_cached --noremote_local_fallback \
  --toolchain_resolution_debug='.*(generator_toolchain_type|tools/cpp:toolchain_type).*' \
  --subcommands //:generate_cpp_user
```

In the verified run, Bazel selected the Linux generator and C++ toolchains. The second build reported `3 remote` with cache reads disabled. The resulting `Address.h`, `Country.h`, and `User.h` matched the local outputs byte for byte.

### What remains open

Building `zipper` explicitly with `--config=rbe --platforms=//:rbe_linux_aarch64_platform @bazel_tools//tools/zip:zipper` reached the remote GCC compiler. Compilation of zlib's `crc32.c` failed because GCC saw malformed contents in `crc32.h`. The local header had the expected opening, and the same remote failure reproduced with one job. This confirms toolchain selection and remote compiler invocation. The standalone `zipper` build and the cause of the header discrepancy remain unverified.
