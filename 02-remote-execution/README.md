# Bazel remote caching and execution with Buildbarn

This lab uses Buildbarn on Docker Desktop for macOS. Run the Bazel examples from the sibling [Bazel Internals lab](../01_bazel_internals/README.md), which contains the actual build targets and pins Bazel 9.3.0.

See [Debugging Bazel remote execution from macOS to Linux](debugging.md) for the generator, Python, and C++ toolchain walkthrough.

## Buildbarn setup

Use the [upstream Docker Compose example](https://github.com/buildbarn/bb-deployments/tree/main/docker-compose). The frontend accepts Bazel requests at `127.0.0.1:8980`. The two storage services back the Action Cache and the content-addressable storage (CAS). The scheduler assigns actions to the worker, and the runner executes commands in a Linux container.

In the Compose checkout, bind the frontend port to `127.0.0.1:8980:8980`. For the cache-only experiment, set `schedulers: {},` in `config/frontend.jsonnet` and start `storage-0`, `storage-1`, and `frontend`. For remote execution, restore the upstream `schedulers` block, then start the scheduler and hardlinking services. Both the hardlinking worker and runner use the same mounted `/worker` directory.

```sh
# From bb-deployments/docker-compose
for shard in 0 1; do
  for store in ac cs cms fsac; do
    mkdir -p "volumes/storage-${store}-${shard}/persistent_state"
  done
done
mkdir -p volumes/worker-hardlinking-ubuntu22-04/{build,cache}

# Cache-only phase
docker compose up -d storage-0 storage-1 frontend

# Remote-execution phase, after restoring the schedulers block
docker compose up -d scheduler runner-installer \
  worker-hardlinking-ubuntu22-04 runner-hardlinking-ubuntu22-04
docker compose restart frontend
docker compose ps -a
```

The long-running services should be up. The one-time runner installer should exit with code 0.

## Experiment 1 · Local execution with a remote cache

Run these commands from `01_bazel_internals`. The first run executes locally and uploads the result. The second uses a fresh output base, so Bazel can retrieve the result from Buildbarn independently of the first build's local outputs.

```sh
bazel --output_base="$(mktemp -d)" build //:generate_cpp_user \
  --remote_cache=grpc://127.0.0.1:8980 \
  --remote_upload_local_results \
  --noremote_accept_cached

bazel --output_base="$(mktemp -d)" build //:generate_cpp_user \
  --remote_cache=grpc://127.0.0.1:8980 \
  --remote_accept_cached
```

**Observed result:** Remote cache reuse worked with a fresh output base.

## Experiment 2 · Remote execution and worker outage

The smoke target `//:test_integration` reads `README.md` and produces `greetings.txt`. The instance name and execution properties below match the upstream hardlinking worker. If the deployment changes, copy them from `config/worker-hardlinking-ubuntu22-04.jsonnet`.

```sh
# From 01_bazel_internals
run_remote_smoke() {
  bazel --output_base="$(mktemp -d)" build //:test_integration \
    --remote_executor=grpc://127.0.0.1:8980 \
    --remote_instance_name=hardlinking \
    --remote_default_exec_properties=OSFamily=linux \
    --remote_default_exec_properties=container-image=docker://ghcr.io/catthehacker/ubuntu:act-22.04@sha256:dd7654ffb01d5b7b54b23b9ce928a1f7f2d08c7b3d7e320b6574b55d7ccde78b \
    --strategy=Genrule=remote \
    --noremote_local_fallback \
    --remote_download_outputs=all \
    --subcommands "$@"
}

run_remote_smoke --noremote_accept_cached
cat bazel-bin/greetings.txt
```

Use `docker compose stop worker-hardlinking-ubuntu22-04` and `docker compose start worker-hardlinking-ubuntu22-04` from the Compose directory. Leave the frontend, scheduler, and storage running. Run the smoke test once per condition with the cache flag shown below.

| Condition | Cache flag | Observed result |
| --- | --- | --- |
| Worker online | `--noremote_accept_cached` | `1 remote`. The worker executed the genrule. |
| Worker stopped | `--noremote_accept_cached` | The action waited at `[Sched]`. The build was interrupted after about 24 seconds. |
| Worker restarted | `--noremote_accept_cached` | `1 remote`. Execution recovered. |
| Worker stopped again | `--remote_accept_cached` | `1 remote cache hit`. Bazel retrieved the stored result with the worker offline. |

## How the files move

On a forced remote execution, Bazel makes the declared inputs available in Buildbarn's CAS. The worker reads `README.md` by digest, runs the genrule, and uploads `greetings.txt` to CAS. The Action Cache maps the action digest to a result record containing the output path and digest. On a hit, Bazel can fetch the output bytes from CAS while the worker is offline.

[Bazel remote caching](https://bazel.build/remote/caching) · [Reading Bazel's remote process summary](https://bazel.build/remote/cache-remote) · [Remote Execution API](https://github.com/bazelbuild/remote-apis)
