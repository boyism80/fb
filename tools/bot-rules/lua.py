import json
import re
from pathlib import Path


def lua_value(value):
    if isinstance(value, bool):
        return 'true' if value else 'false'
    elif isinstance(value, (int, float)):
        return str(value)
    elif isinstance(value, str):
        return '"' + value.replace('\\', '\\\\').replace('"', '\\"') + '"'
    elif len(value) == 0:
        return '{}'
    elif isinstance(value, list):
        return '{ ' + ', '.join(lua_value(item) for item in value) + ' }'
    else:
        return '{ ' + ', '.join(f'{lua_key(key)} = {lua_value(item)}' for key, item in value.items()) + ' }'


def lua_key(key):
    if isinstance(key, str) and key.isascii() and key.isidentifier():
        return key
    return f'[{lua_value(key)}]'


STRINGS = Path(__file__).resolve().parents[2] / 'server' / 'game' / 'json' / 'string.json'
TEXT = re.compile(r"""text\(\s*(['"])([A-Za-z0-9_]+)\1\s*([,)])""")
strings = None


def texts():
    global strings
    if strings is None:
        strings = {key: row['ko'] or '' for key, row in json.loads(STRINGS.read_text(encoding='utf-8')).items()}
    return strings


MODEL_TEXT_FIELDS = {'name', 'desc', 'unit', 'message'}


def model(path):
    table = texts()

    def resolve(value):
        if isinstance(value, dict):
            return {key: table.get(item, item) if key in MODEL_TEXT_FIELDS and isinstance(item, str) else resolve(item)
                    for key, item in value.items()}
        elif isinstance(value, list):
            return [resolve(item) for item in value]
        return value

    return resolve(json.loads(Path(path).read_text(encoding='utf-8')))


def quoted(value):
    return "'" + value.replace('\\', '\\\\').replace("'", "\\'").replace('\n', '\\n') + "'"


def expand(source):
    table = texts()

    def replace(found):
        value = re.sub(r'\{[^{}]*\}', '%s', table.get(found.group(2), found.group(2)))
        if found.group(3) == ')':
            return quoted(value)
        return 'string.format(' + quoted(value) + ','

    return TEXT.sub(replace, source)


def script(path, errors='strict'):
    return expand(Path(path).read_text(encoding='utf-8', errors=errors))
