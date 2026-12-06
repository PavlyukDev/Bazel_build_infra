SchemeGeneratorInfo = provider(
    doc = "Information about ho to invoke scheme generator",
    fields = ["generator_binary"]
)

def _generator_toolchain_impl(ctx):
    toolchain_info = platform_common.ToolchainInfo(
        generatorinfo = SchemeGeneratorInfo(
            # Extract as (files_to_run)[https://bazel.build/rules/lib/providers/DefaultInfo#files_to_run]
            # it makes generator_binary an actual binary
            generator_binary = ctx.attr.generator_binary[DefaultInfo].files_to_run
        )
    )

    return [toolchain_info]

generator_toolchain = rule(
    implementation = _generator_toolchain_impl,
    attrs = {
        "generator_binary": attr.label(
            executable = True,
            cfg = "exec",
            mandatory = True
        )
    },
)
