
SchemeInfo = provider(
    fields = {
        "schemes" : "depset of all  Scheme json files needed by this target and its deps"
    }
)

Report = provider(
    fields = {
        'target_deps': 'the depset of target deps'
    }
)

def _dependency_graph_aspect(target, ctx):
    out = ctx.actions.declare_file(ctx.label.name + '.schema_deps.txt')

    direct_edges = []
    transitive_edges = []
    for dep in ctx.rule.attr.deps:
        direct_edges.append('//{}:{} -> //{}:{}'.format(target.label.package, target.label.name, dep.label.package, dep.label.name))
        if Report in dep:
            transitive_edges.append(dep[Report].target_deps)


    all_edges = depset(
        direct = direct_edges,
        transitive = transitive_edges,
        order = 'preorder'
    )

    lines = all_edges.to_list()
    ctx.actions.write(
        output = out,
        content = '\n'.join(lines) + '\n'
    )

    return [
        Report(
            target_deps = all_edges
        ),
        OutputGroupInfo(schema_report = depset([out]))
    ]

dependency_graph_aspect = aspect(
    implementation = _dependency_graph_aspect,
    attr_aspects = ['deps'],
)

def _scheme_library_imp(ctx):
    all_schemes = depset(
        direct = ctx.files.srcs,
        transitive = [dep[SchemeInfo].schemes for dep in ctx.attr.deps]
    )

    return [
        DefaultInfo(files = depset(ctx.files.srcs)),
        SchemeInfo(schemes = all_schemes),
    ]

scheme_library = rule(
    implementation = _scheme_library_imp,
    attrs = {
        "srcs": attr.label_list(allow_files = [".json"]),
        "deps": attr.label_list(providers = [SchemeInfo])
    }
)