load(":scheme_library.bzl", "SchemeInfo")
load("@bazel_skylib//lib:paths.bzl", "paths")

def _dto_generator_impl(ctx):
    toolchain = ctx.toolchains["//:generator_toolchain_type"]
    generator_binary = toolchain.generatorinfo.generator_binary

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
            executable = generator_binary,
            arguments = args,
            inputs = [scheme],
            outputs = [swift_file],
            toolchain = "//:generator_toolchain_type"
        )

    return [DefaultInfo(files = depset(swift_files))]


_dto_generator = rule(
    implementation = _dto_generator_impl,
    attrs = {
        "srcs": attr.label_list(providers = [SchemeInfo]),
        "output_dir": attr.string(mandatory = False, default = 'generated')
    },
    toolchains = ["//:generator_toolchain_type"]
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
