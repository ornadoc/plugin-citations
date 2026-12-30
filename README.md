<p><a href="https://ornadoc.com"><img src="https://ornadoc.com/logo.svg" alt="Ornadoc" height="40"></a></p>

# citations

An [Ornadoc](https://ornadoc.com) plugin that cites sources from a BibTeX file, such as an export from Zotero or Google Scholar, and lists them at the end of the page. It works in PDFs.

```markdown
Programs are written for people to read :cite[knuth84, p. 97].

## References

::: bibliography
```

This gives "(Knuth, 1984, p. 97)", linked to the entry in the list:

> Knuth, D. E. (1984). Literate Programming. *The Computer Journal*, 27(2), 97-111. https://doi.org/10.1093/comjnl/27.2.97

## Installation

You need the `orna` CLI, see [installing Ornadoc](https://github.com/ornadoc/ornadoc#install), plus `bash`, `awk` and `sort`. On Windows, run `orna` from Git Bash or WSL. Then:

```sh
orna plugin add https://github.com/ornadoc/plugin-citations   # or a local folder: orna plugin add ./plugin-citations
orna plugin list   # citations should be listed
```

`orna plugin add` copies the plugin into your plugins folder:

| System | Folder |
|--------|--------|
| Linux | `~/.config/orna/plugins/citations` |
| macOS | `~/Library/Application Support/orna/plugins/citations` |
| Windows | `%AppData%\orna\plugins\citations` |

Set `ORNA_PLUGINS=/path/to/folder` to use another folder, for example one in your project so CI uses the same plugins. Update with `orna plugin update citations`, remove with `orna plugin remove citations`.

## Usage

Save your sources as `references.bib` in the document's folder. In a website it can also be in a folder above it, so all pages can share the one at the top of the site.

| Write | You get |
|-------|---------|
| `:cite[knuth84]` | (Knuth, 1984) |
| `:cite[knuth84, p. 97]` | (Knuth, 1984, p. 97) |
| `:cite[knuth84; dijkstra68]` | (Knuth, 1984; Dijkstra, 1968) |
| `::: bibliography` | The list of sources, sorted by author |

- The list shows the sources the page cites. On a page that cites none, it shows the whole file: a list of publications.
- Hiding the others is done by a script in the page. Without JavaScript, in the site's search and in an editable PowerPoint export (`-editable`), the whole file is listed.
- Two works with the same authors and year become 2001a and 2001b, in the order of the file.
- A key that is not in the file stops the build, so a typo never reaches your readers.

**A website build publishes `references.bib`**, like any other file of the site. Exports from Zotero and similar tools can hold private notes and `file` fields with folder names of your computer, so remove those first.

## The style

Author and year, close to APA. Numbered styles such as [1], and other styles, are not supported: `orna` runs the plugin once for each citation, so it cannot count them.

It reads the fields `author`, `editor`, `title`, `year` or `date`, `journal` or `journaltitle`, `booktitle`, `volume`, `number`, `pages`, `edition`, `publisher`, `school`, `institution`, `organization`, `howpublished`, `note`, `doi` and `url`, `@string` abbreviations and LaTeX accents such as `{\"o}`. Math in titles stays as it is typed.

## Documentation

- [citations plugin page](https://ornadoc.com/plugins/citations/)
- [All Ornadoc plugins](https://ornadoc.com/plugins/) and [how to write your own](https://ornadoc.com/dev/plugins/)

## Development

The self-test installs the plugin in a temporary folder, builds a small site and checks the citations. If it finds Chrome, or the one in `ORNA_CHROME`, it also checks that uncited sources are hidden. It uses `orna` from your `PATH`, or the one in `ORNA`:

```sh
ORNA=/path/to/orna ./test.sh
```

## Security

Please report vulnerabilities privately through [GitHub's private vulnerability reporting](https://github.com/ornadoc/ornadoc/security/advisories/new), not in a public issue.

## License

MIT - see [LICENSE](LICENSE).
