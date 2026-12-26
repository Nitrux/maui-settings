"""Check the sidebar's source index against every supported translation."""

import gettext
import io
from pathlib import Path
import re
import subprocess
import unittest


ROOT = Path(__file__).resolve().parents[1]
SOURCE = (ROOT / "src/main.cpp").read_text(encoding="utf-8")


def pattern(name):
    # Run the application's extraction expressions against the real QML pages.
    literal = SOURCE.split(f"QRegularExpression {name}(", 1)[1].split("QStringLiteral(", 1)[1]
    delimiter, body = literal.split("(", 1)
    return re.compile(body.split(')' + delimiter[2:] + '"', 1)[0], re.M | re.S)


def card_labels():
    comments = pattern("comments")
    cards = pattern("cardPattern")
    labels = pattern("labelPattern")
    fields = pattern("modelPattern")
    for page in (ROOT / "src/views/sidebar").glob("*/*Page.qml"):
        source = comments.sub("", page.read_text(encoding="utf-8"))
        for card in cards.finditer(source):
            terms = labels.findall(card[0])
            for field, message in fields.findall(source):
                if f"modelData.{field}" in card[0] or f"cardData.{field}" in card[0]:
                    terms.append(message)
            yield page.stem, terms


def catalogs():
    yield "English", gettext.NullTranslations()
    directory = ROOT / "translations/locale"
    sources = {p.parent.name: p for p in (ROOT / "po").glob("*/maui-settings.po")}
    packaged = {p.parents[1].name: p for p in directory.glob("*/LC_MESSAGES/maui-settings.mo")}
    for language in sorted(sources.keys() | packaged.keys()):
        data = subprocess.check_output(["msgfmt", "-o", "-", sources[language]])
        yield language + " source", gettext.GNUTranslations(io.BytesIO(data))
        with packaged[language].open("rb") as stream:
            yield language + " packaged", gettext.GNUTranslations(stream)


class SidebarSearchTest(unittest.TestCase):
    def test_translated_card_labels(self):
        cards = list(card_labels())
        pages = list((ROOT / "src/views/sidebar").glob("*/*Page.qml"))
        self.assertEqual(len(cards), sum(p.read_text(encoding="utf-8").count("cardColor(this)") for p in pages))
        self.assertTrue(all(terms for _, terms in cards))
        self.assertEqual({p.stem for p in pages}, {name for name, _ in cards})
        # These pages also contain time-related dialog and dropdown strings.
        # Derive expected hits independently from their static on-card labels.
        visible = {
            p.stem: re.findall(r'^ {12,}(?:label[12]\.text|text[12]): i18n\("([^"]+)"',
                               p.read_text(encoding="utf-8"), re.M)
            for p in pages if p.stem in {"AccessibilityPage", "BatteryPage"}
        }
        for language, catalog in catalogs():
            with self.subTest(language=language):
                translate = catalog.gettext
                if language != "English":
                    self.assertNotEqual(translate("Time"), "Time")
                time = translate("Time").lower()
                for page, labels in visible.items():
                    expected = any(time in translate(label).lower() for label in labels)
                    actual = any(time in translate(term).lower()
                                 for name, terms in cards if name == page for term in terms)
                    self.assertEqual(actual, expected, (page, time))

                for page, heading, label in [
                    ("SystemPage", "Date and Time", "Time"),
                    ("GreeterPage", "Appearance", "Time format"),
                    ("LockScreenPage", "Appearance", "Time format"),
                    ("BatteryPage", "Battery History", "Aggregate charge level and discharge rate history."),
                ]:
                    query = translate(label).lower()
                    self.assertTrue(any(
                        name == page and heading in terms
                        and any(query in translate(term).lower() for term in terms)
                        for name, terms in cards
                    ), (page, query))

                for page, excluded in [
                    ("AccessibilityPage", "Select Time"),
                    ("BatteryPage", "Last 24 hours"),
                    ("LockScreenPage", "Battery check interval"),
                ]:
                    query = translate(excluded).lower()
                    self.assertFalse(any(
                        query in translate(term).lower()
                        for name, terms in cards if name == page for term in terms
                    ), (page, query))


if __name__ == "__main__":
    unittest.main()
