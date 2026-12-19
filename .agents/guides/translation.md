# Translation

All text that users see is translated, by volunteers on Weblate. They see each string alone, without its context. CI (`i18nCheck.yml`) fails for some of the mistakes below. Reference: [translation in JASP](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/translate.md).

## Rules

- **Translate** titles, column names, overtitles, footnotes, error messages, and in QML every `title`, `label`, `info` and other visible text.
- **Do not translate** empty strings (never `gettext("")`), symbols alone (`"p"`, `"df"`, `"\u03B2"`), formulas, code, names of options.
- **Whole sentences.** Never build them from translated pieces with `paste()`, or from a `gettext()` inside a `gettextf()`, because the grammar differs between languages. Use `switch()` with whole strings.
- **Clear on their own:** `gettext("Scale variable")` rather than `gettext("Scale")`.
- **Several values:** number the placeholders from `%1$s`.
- **Percent signs** are `%%` in `gettextf()`, and do not belong in `gettext()`.
- **Non-ASCII characters** are written as `\uXXXX`. In R, pass symbols as values.
- **No links** inside translated strings. Pass them as values.

## R

```r
gettext("Descriptive Statistics")
gettextf("Number of factor levels is %1$s in %2$s", levels, variable)
gettextf("%s%% CI for Mean Difference", 100 * options[["ciLevel"]])
gettextf("McDonald's %s", "\u03C9")
sprintf(ngettext(n, "%d observation removed", "%d observations removed"), n)

switch(type,
  prior     = gettext("Conditional prior plots"),
  posterior = gettext("Conditional posterior plots"))

bquote(paste(.(gettext("Population proportion")), ~theta)) # axis title
```

## QML

```qml
label: qsTr("Group %1 of %2").arg(index).arg(total)
info:  qsTr("See the <a href='%1'>documentation</a>.").arg("https://example.org")
values: [
	{ label: qsTr("Cohen's d"),		value: "cohen" },
	{ label: qsTr("Glass' delta"),	value: "glass" }
]
```

## Files

`po/`, `inst/po/` and `inst/qml/translations/` are generated: `translations.yml` extracts the strings every week, and Weblate opens pull requests with new translations. Do not edit or regenerate them.
