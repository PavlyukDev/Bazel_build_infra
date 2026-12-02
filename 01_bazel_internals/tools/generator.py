import argparse
import json
from pathlib import Path

REQUIRED_FIELDS = ['name', 'fields']
SUPPORTED_TYPES = {
    'boolean'   : 'Bool',
    'string'    : 'String',
    'integer'   : 'Int'
    }

UNSUPPORTED_NAMES = [
    'class',
    'protocol',
    'enum',
    'struct'
    # Update later if needed
]

def _parse_scheme(scheme_path):
    with open(scheme_path, 'r', encoding='utf-8') as file:
        return json.load(file)

def _verify_property_name(name):
    if name in UNSUPPORTED_NAMES:
        raise ValueError(f'Property name {name} is not supported')

def _validate_scheme(scheme, scheme_path):
    if not isinstance(scheme, dict):
        raise ValueError(f'The scheme at path {scheme_path} is not a valid dictionary')
    
    for key in REQUIRED_FIELDS:
        if key not in scheme:
            raise ValueError(f"Can't find the required key {key} in the scheme")

    name = scheme['name']
    if not isinstance(name, str) or not name.isidentifier():
        raise ValueError(f'The "name" variable must be a string')

    _verify_property_name(name)

    if not isinstance(scheme['fields'], dict):
        raise ValueError(f'The "fields" variable must be a dictionary')

    for field_name, field_type in scheme['fields'].items():
        _verify_property_name(field_name)
        if not isinstance(field_type, str) or field_type not in SUPPORTED_TYPES:
            raise ValueError(f"The type '{field_type}' is not supported")
        if not isinstance(field_name, str) or not field_name.isidentifier():
            raise ValueError(f"Invalid field name: '{field_name}'")


def _generate_scheme(scheme, model_path):
    lines = [ f"public struct {scheme['name']} {{\n"]
    init_definition = []
    init_body = []
    for field_name, type in scheme['fields'].items():
        swift_type = SUPPORTED_TYPES[type]
        lines.append(f'  public let {field_name}: {swift_type}\n')
        init_definition.append(f'{field_name}: {swift_type}')
        init_body.append(f'    self.{field_name} = {field_name}\n')

    lines.append(f"\n  public init({', '.join(init_definition)}) {{\n")
    lines += init_body
    lines.append("  }\n")
    lines.append("}")

    model_path.parent.mkdir(parents=True, exist_ok=True)
    with open (model_path, 'w', encoding='utf-8') as model:
        model.writelines(lines)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--scheme-path", required=True, type=Path, help='The path to the the json scheme')
    parser.add_argument("--model-path", required=True, type=Path, help='The name of the generated swift file')
    args = parser.parse_args()
    
    try:
        json_schema = _parse_scheme(args.scheme_path)
        _validate_scheme(json_schema, args.scheme_path)
    except json.JSONDecodeError as exc:
        parser.exit(
            1,
            f"error: {args.scheme_path}:{exc.lineno}:{exc.colno}: {exc.msg}\n",
        )
    except UnicodeDecodeError:
        parser.exit(1, f"error: {args.scheme_path}: expected UTF-8 input\n")
    except OSError as exc:
        parser.exit(
            1, f"error: cannot read schema {args.scheme_path}: {exc.strerror}\n"
        )
    except ValueError as exc:
        parser.exit(1, f"error: {args.scheme_path}: {exc}\n")

    try:
        _generate_scheme(json_schema, args.model_path)
    except OSError as exc:
        parser.exit(
            1, f"error: cannot write Swift output {args.model_path}: {exc.strerror}\n"
        )

if __name__ == '__main__':
    main()
