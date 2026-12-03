load(":scheme_library.bzl", "SchemeInfo")
load("@bazel_skylib//lib:paths.bzl", "paths")

def _dto_generator_impl(ctx):
    all_schemes = depset(transitive = [target[SchemeInfo].schemes for target in ctx.attr.srcs])

    swift_files = []
    seen = []

    for scheme in all_schemes.to_list():
        basename = paths.replace_extension(scheme.basename, ctx.attr._file_extension)
        if basename in seen:
            fail("The name {} has been used already. Rename the scheme {}".format(basename, scheme.path))
        seen.append(basename)

        swift_file = ctx.actions.declare_file('{}/{}'.format(ctx.attr.output_dir, basename))
        swift_files.append(swift_file)
        args = ["--scheme-path", scheme.path, "--model-path", swift_file.path, "--language", ctx.attr._language]

        ctx.actions.run(
            executable = ctx.executable.tool,
            arguments = args,
            inputs = [scheme],
            outputs = [swift_file]
        )

    return [DefaultInfo(files = depset(swift_files))]


_dto_generator = rule(
    implementation = _dto_generator_impl,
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

swift_dto_generator = rule(
    implementation = lambda ctx: ctx.super(),
    parent = _dto_generator,
    attrs = {
        "_language":  attr.string(default = "swift"),
        "_file_extension":  attr.string(default = ".swift")
    }
)

cpp_dto_generator = rule(
    implementation = lambda ctx: ctx.super(),
    parent = _dto_generator,
    attrs = {
        "_language":  attr.string(default = "cpp"),
        "_file_extension":  attr.string(default = ".h")
    }
)
