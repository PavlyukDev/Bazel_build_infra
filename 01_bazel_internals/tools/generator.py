import argparse
import json
from pathlib import Path

REQUIRED_FIELDS = ['name', 'fields']
SUPPORTED_TYPES = {
    'boolean'   : 'Bool',
    'string'    : 'String',
    'integer'   : 'Int'
    }

def _parse_scheme(scheme_path):
    with open(scheme_path, 'r') as file:
        return json.load(file)

def _validate_scheme(scheme, scheme_path):
    if not isinstance(scheme, dict):
        raise Exception(f'The scheme at path {scheme_path} is not a valid dictionary')
    
    for key in REQUIRED_FIELDS:
        if key not in scheme:
            raise Exception(f"Can't find the required key {key} in the scheme")

    if not isinstance(scheme['name'], str) or not scheme['name'].isidentifier():
        raise Exception(f'The "name" variable must be a string')

    if not isinstance(scheme['fields'], dict):
        raise Exception(f'The "fields" variable must be a dictionary')

    for field_name, field_type in scheme['fields'].items():
        if not isinstance(field_type, str) or field_type not in SUPPORTED_TYPES:
            raise ValueError(f"The type '{field_type}' is not supported")
        if not isinstance(field_name, str) or not field_name.isidentifier():
            raise ValueError(f"Invalid field name: '{field_name}'")


def _generate_scheme(scheme, model_path):
    lines = [ f"struct {scheme['name']} {{\n"]
    for field_name, type in scheme['fields'].items():
        lines.append(f'  let {field_name}: {SUPPORTED_TYPES[type]}\n')

    lines.append("}")

    model_path.parent.mkdir(parents=True, exist_ok=True)
    with open (model_path, 'w', encoding='utf-8') as model:
        model.writelines(lines)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--scheme-path", required=True, type=Path, help='The path to the the json scheme')
    parser.add_argument("--model-path", required=True, type=Path, help='The name of the generated swift file')
    args = parser.parse_args()

    if not args.scheme_path.exists():
        raise Exception(f"Can't find the scheme at {args.scheme_path}")
    
    json_scheme = _parse_scheme(args.scheme_path)
    _validate_scheme(json_scheme, args.scheme_path)
    _generate_scheme(json_scheme, args.model_path)

if __name__ == '__main__':
    main()
