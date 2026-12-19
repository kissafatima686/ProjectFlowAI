import json

from .schemas import PlanPhase


class PhaseStreamParser:
    """Extracts complete phase objects from Gemini's partial JSON stream."""

    def __init__(self) -> None:
        self._buffer = ""
        self._cursor = 0
        self._array_started = False
        self._inside_object = False
        self._object_start = 0
        self._object_depth = 0
        self._inside_string = False
        self._escaped = False
        self._array_closed = False

    def feed(self, chunk: str) -> list[PlanPhase]:
        self._buffer += chunk
        if not self._array_started:
            key_index = self._buffer.find('"phases"')
            if key_index < 0:
                return []
            array_index = self._buffer.find("[", key_index + len('"phases"'))
            if array_index < 0:
                return []
            self._cursor = array_index + 1
            self._array_started = True

        completed: list[PlanPhase] = []
        while self._cursor < len(self._buffer) and not self._array_closed:
            character = self._buffer[self._cursor]
            if not self._inside_object:
                if character in " \t\r\n,":
                    self._cursor += 1
                    continue
                if character == "]":
                    self._array_closed = True
                    self._cursor += 1
                    break
                if character != "{":
                    raise ValueError("Gemini returned malformed phase JSON.")
                self._inside_object = True
                self._object_start = self._cursor
                self._object_depth = 1
                self._inside_string = False
                self._escaped = False
                self._cursor += 1
                continue

            if self._inside_string:
                if self._escaped:
                    self._escaped = False
                elif character == "\\":
                    self._escaped = True
                elif character == '"':
                    self._inside_string = False
            elif character == '"':
                self._inside_string = True
            elif character == "{":
                self._object_depth += 1
            elif character == "}":
                self._object_depth -= 1
                if self._object_depth == 0:
                    phase_json = self._buffer[
                        self._object_start : self._cursor + 1
                    ]
                    try:
                        completed.append(PlanPhase.model_validate_json(phase_json))
                    except (ValueError, json.JSONDecodeError) as error:
                        raise ValueError(
                            "Gemini returned an invalid project-plan phase."
                        ) from error
                    self._inside_object = False
            self._cursor += 1
        return completed
