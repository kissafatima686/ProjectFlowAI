from app.stream_parser import PhaseStreamParser


def test_parser_emits_only_complete_phases_across_arbitrary_chunks() -> None:
    parser = PhaseStreamParser()
    chunks = [
        '{"phases":[{"title":"Discovery","outcome":"Set {scope}",',
        '"tasks":["Confirm \\"MVP\\"","Review brief"]},',
        '{"title":"Delivery","outcome":"Build and test","tasks":["Build","Test"]}',
        '],"assumptions":["Dates are estimates"]}',
    ]

    emitted = []
    for chunk in chunks:
        emitted.extend(parser.feed(chunk))

    assert [phase.title for phase in emitted] == ["Discovery", "Delivery"]
    assert emitted[0].outcome == "Set {scope}"
    assert emitted[0].tasks[0] == 'Confirm "MVP"'
