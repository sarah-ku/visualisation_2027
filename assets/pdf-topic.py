#!/usr/bin/env python3
"""Extract an inclusive page range while retaining its PDF navigation."""

import argparse
from pathlib import Path
from urllib.parse import quote, urljoin, urlsplit

from pypdf import PdfReader, PdfWriter
from pypdf.generic import DictionaryObject, NameObject, TextStringObject


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input_pdf", type=Path)
    parser.add_argument("output_pdf", type=Path)
    parser.add_argument("first_page", type=int, help="First page, starting at 1")
    parser.add_argument("last_page", type=int, help="Last page, inclusive")
    parser.add_argument("--site-url", help="Website root for links outside this topic")
    args = parser.parse_args()
    if args.input_pdf.resolve() == args.output_pdf.resolve():
        parser.error("The output must differ from the input PDF.")

    reader = PdfReader(args.input_pdf)
    if not 1 <= args.first_page <= args.last_page <= len(reader.pages):
        parser.error(f"Select pages between 1 and {len(reader.pages)}.")

    if args.site_url:
        book_url = urljoin(args.site_url, args.input_pdf.name)
        for page in reader.pages[args.first_page - 1 : args.last_page]:
            for reference in page.get("/Annots", []):
                annotation = reference.get_object()
                action = annotation.get("/A")
                if not action:
                    continue
                action = action.get_object()
                if action.get("/S") == "/URI":
                    uri = str(action.get("/URI", ""))
                    if not urlsplit(uri).scheme:
                        action[NameObject("/URI")] = TextStringObject(
                            urljoin(args.site_url, uri)
                        )
                elif action.get("/S") == "/GoTo":
                    name = action.get("/D")
                    destination = reader.named_destinations.get(name) if isinstance(name, str) else None
                    if destination is None:
                        continue
                    target_page = reader.get_destination_page_number(destination)
                    if not args.first_page - 1 <= target_page < args.last_page:
                        annotation[NameObject("/A")] = DictionaryObject({
                            NameObject("/S"): NameObject("/URI"),
                            NameObject("/URI"): TextStringObject(
                                book_url + "#nameddest=" + quote(name, safe="")
                            ),
                        })

    writer = PdfWriter()
    writer.append(
        reader,
        pages=(args.first_page - 1, args.last_page),
        import_outline=True,
    )
    writer.write(args.output_pdf)
    writer.close()


if __name__ == "__main__":
    main()
