def _swift_dto_generator(ctx):
    swift_file = ctx.actions.declare_file(ctx.attr.output_name)

    args = ["--scheme-path", ctx.file.scheme.path, "--model-path", swift_file.path]

    ctx.actions.run(
        executable = ctx.executable.tool,
        arguments = args,
        inputs = [ctx.file.scheme],
        outputs = [swift_file]
    )

    return [DefaultInfo(files = depset([swift_file]))]

swift_dto_generator = rule(
    implementation = _swift_dto_generator,
    attrs = {
        "tool": attr.label(
            default = Label('//tools:generator'),
            executable = True,
            cfg = "exec"
        ),
        "scheme": attr.label(allow_single_file = True),
        "output_name": attr.string(mandatory = True)
    }
)
