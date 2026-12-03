load(":scheme_library.bzl", "SchemeInfo")
load("@bazel_skylib//lib:paths.bzl", "paths")

def _swift_dto_generator(ctx):
    all_schemes = depset(transitive = [target[SchemeInfo].schemes for target in ctx.attr.srcs])

    swift_files = []
    seen = []
    for scheme in all_schemes.to_list():
        basename = paths.replace_extension(scheme.basename, ".swift")
        if basename in seen:
            fail("The name {} has been used already. Rename the scheme {}".format(basename, scheme.path))
        seen.append(basename)

        swift_file = ctx.actions.declare_file('{}/{}'.format(ctx.attr.output_dir, basename))
        swift_files.append(swift_file)
        args = ["--scheme-path", scheme.path, "--model-path", swift_file.path, "--language", "swift"]

        ctx.actions.run(
            executable = ctx.executable.tool,
            arguments = args,
            inputs = [scheme],
            outputs = [swift_file]
        )

    return [DefaultInfo(files = depset(swift_files))]

swift_dto_generator = rule(
    implementation = _swift_dto_generator,
    attrs = {
        "tool": attr.label(
            default = Label('//tools:generator'),
            executable = True,
            cfg = "exec"
        ),
        "srcs": attr.label_list(providers = [SchemeInfo]),
        "output_dir": attr.string(mandatory = False, default = 'generated')
    }
)
