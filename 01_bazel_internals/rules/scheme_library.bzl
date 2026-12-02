
SchemeInfo = provider(
    fields = {
        "schemes" : "depset of all  Scheme json files needed by this target and its deps"
    }
)

def _scheme_library_imp(ctx):
    all_schemes = depset(
        direct = ctx.files.srcs,
        transitive = [dep[SchemeInfo].schemes for dep in ctx.attr.deps]
    )

    return [
        DefaultInfo(files = depset(ctx.files.srcs)),
        SchemeInfo(schemes = all_schemes)
    ]

scheme_library = rule(
    implementation = _scheme_library_imp,
    attrs = {
        "srcs": attr.label_list(allow_files = [".json"]),
        "deps": attr.label_list(providers = [SchemeInfo])
    }
)