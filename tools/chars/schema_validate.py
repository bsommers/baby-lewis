"""Minimal JSON Schema (draft 2020-12 subset) validator, stdlib only, so it runs inside Blender's Python.
Supports: type, enum, const, required, properties, additionalProperties(false|schema), items, minItems,
maxItems, minimum, maximum, pattern. Unknown keywords are ignored. If the `jsonschema` package exists the
CLI also cross-checks with it."""
import json, re, sys

_T = {"object": dict, "array": list, "string": str, "boolean": bool, "null": type(None)}


def _is_type(v, t):
    if t == "number":
        return isinstance(v, (int, float)) and not isinstance(v, bool)
    if t == "integer":
        return isinstance(v, int) and not isinstance(v, bool)
    return isinstance(v, _T[t])


def validate(inst, schema, path="$"):
    errs = []
    if "const" in schema and inst != schema["const"]:
        errs.append(f"{path}: expected {schema['const']!r}")
    if "enum" in schema and inst not in schema["enum"]:
        errs.append(f"{path}: {inst!r} not in {schema['enum']}")
    t = schema.get("type")
    if t and not _is_type(inst, t):
        return errs + [f"{path}: expected {t}, got {type(inst).__name__}"]
    if isinstance(inst, (int, float)) and not isinstance(inst, bool):
        if "minimum" in schema and inst < schema["minimum"]:
            errs.append(f"{path}: {inst} < minimum {schema['minimum']}")
        if "maximum" in schema and inst > schema["maximum"]:
            errs.append(f"{path}: {inst} > maximum {schema['maximum']}")
    if isinstance(inst, str) and "pattern" in schema and not re.search(schema["pattern"], inst):
        errs.append(f"{path}: {inst!r} does not match {schema['pattern']}")
    if isinstance(inst, list):
        if "minItems" in schema and len(inst) < schema["minItems"]:
            errs.append(f"{path}: fewer than {schema['minItems']} items")
        if "maxItems" in schema and len(inst) > schema["maxItems"]:
            errs.append(f"{path}: more than {schema['maxItems']} items")
        if "items" in schema:
            for i, x in enumerate(inst):
                errs += validate(x, schema["items"], f"{path}[{i}]")
    if isinstance(inst, dict):
        for r in schema.get("required", []):
            if r not in inst:
                errs.append(f"{path}: missing required '{r}'")
        props = schema.get("properties", {})
        ap = schema.get("additionalProperties", True)
        for k, v in inst.items():
            if k in props:
                errs += validate(v, props[k], f"{path}.{k}")
            elif ap is False:
                errs.append(f"{path}: unexpected property '{k}'")
            elif isinstance(ap, dict):
                errs += validate(v, ap, f"{path}.{k}")
    return errs


def main(argv):
    schema = json.load(open(argv[0]))
    rc = 0
    for p in argv[1:]:
        inst = json.load(open(p))
        errs = validate(inst, schema)
        try:
            import jsonschema
            v = jsonschema.Draft202012Validator(schema)
            errs += [f"jsonschema: {e.json_path}: {e.message}" for e in v.iter_errors(inst)]
        except ImportError:
            pass
        print(("OK   " if not errs else "FAIL ") + p)
        for e in errs:
            print("   ", e)
        rc |= bool(errs)
    return rc


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
