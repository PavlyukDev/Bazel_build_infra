def _multi_mode_transition_impl(_, __):
    return {
        "Debug":        {"//command_line_option:compilation_mode": "dbg"},
        "Optimization": {"//command_line_option:compilation_mode": "opt"},
    }

multi_mode_transition = transition(
    implementation = _multi_mode_transition_impl,
    inputs = [],
    outputs = ["//command_line_option:compilation_mode"]
)

def _multi_compilation_mode_impl(ctx):
    return [
        DefaultInfo(
            files = depset(
                transitive = [
                    ctx.split_attr.target["Debug"].files,
                    ctx.split_attr.target["Optimization"].files
                ]
            )
        )
    ]

multi_compilation_mode = rule(
    implementation = _multi_compilation_mode_impl,
    attrs = {
        "target": attr.label(cfg = multi_mode_transition)
    }
)

