---
paths:
  - "**/R/*.R"
  - "**/inst/qml/*.qml"
  - "**/po/**"
---

# Translation (i18n) Instructions

## 1) Core Principle

**ALL user-visible text must be wrapped for translation.**

This module is translated into multiple languages via Weblate integration. Translators see each string alone, without its context. So keep sentences whole, and never build them from translated pieces with `paste()`.

Reference: [translation in JASP](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/translate.md). In CI, `i18nCheck.yml` fails for an empty `gettext()`, several placeholders without numbers, numbering that does not start at `%1$s`, a `%` in `gettext()`, and a link inside a translated string.

## 2) R Code Translation

### Use `gettext()` for static strings:
```r
# Single string
message <- gettext("Analysis complete")

# Table titles
tab <- createJaspTable(title = gettext("Descriptive Statistics"))

# Error messages
tab$setError(gettext("Insufficient observations"))
```

### Use `gettextf()` for dynamic strings:
```r
# Single placeholder
msg <- gettextf("Variable %s has insufficient data", varName)

# Multiple placeholders - use numbered format for translators
msg <- gettextf("Number of factor levels is %1$s in %2$s", nLevels, varName)

# Percentage signs must be doubled
label <- gettextf("%s%% CI for Mean Difference", 100 * alpha)
```

### Use `ngettext()` for plurals:
```r
msg <- sprintf(ngettext(n,
                        "%d observation removed",
                        "%d observations removed"),
               n)
```

### No nested calls:
```r
# WRONG
gettextf("Conditional %s plots", gettext("prior"))

# CORRECT - whole strings, because the grammar differs between languages
switch(type,
  prior     = gettext("Conditional prior plots"),
  posterior = gettext("Conditional posterior plots"))
```

### Column overtitles with dynamic content:
```r
if (options$confidenceInterval) {
  ciLabel <- gettextf("%s%% CI", 100 * options$confidenceIntervalLevel)
  tab$addColumnInfo("lower", gettext("Lower"), overtitle = ciLabel)
  tab$addColumnInfo("upper", gettext("Upper"), overtitle = ciLabel)
}
```

## 3) QML Translation

### Wrap all visible strings with `qsTr()`:
```qml
CheckBox
{
  name:  "descriptives"
  label: qsTr("Descriptive statistics")

  CheckBox
  {
    name:  "confidenceInterval"
    label: qsTr("Confidence interval")
    info:  qsTr("Display confidence intervals for effect sizes")
  }
}
```

### Dynamic text and links:
```qml
label: qsTr("Group %1 of %2").arg(index).arg(total)
info:  qsTr("See the <a href='%1'>documentation</a>.").arg("https://example.org")
```

### For groups and sections:
```qml
Group
{
  title: qsTr("Additional Statistics")

  CheckBox
  {
    label: qsTr("Effect size")
  }
}

Section
{
  title: qsTr("Advanced Options")

  DoubleField
  {
    label: qsTr("Prior scale")
  }
}
```

### Radio buttons and dropdowns:
```qml
RadioButtonGroup
{
  name:  "hypothesis"
  title: qsTr("Alternative Hypothesis")

  RadioButton
  {
    value: "twoSided"
    label: qsTr("Two-sided")
  }

  RadioButton
  {
    value: "greater"
    label: qsTr("Greater than")
  }
}

DropDown
{
  name:   "effectSize"
  label:  qsTr("Effect Size")
  values: [
    { label: qsTr("Cohen's d"),     value: "cohen" },
    { label: qsTr("Glass' delta"),  value: "glass" }
  ]
}
```

## 4) Translation Rules

### DO wrap for translation:
- ✅ Table/plot/container titles
- ✅ Column names and overtitles
- ✅ Error messages and warnings
- ✅ Footnotes and citations
- ✅ All QML labels, titles, and info text
- ✅ Help text and descriptions
- ✅ Button labels and tooltips

### DON'T wrap for translation:
- ❌ Empty strings: `""` (NEVER mark for translation)
- ❌ Variable names (internal identifiers)
- ❌ Symbols alone: `"\u03B2"` (β), `"p"`, `"t"`, `"df"`
- ❌ Mathematical expressions
- ❌ Code or syntax
- ❌ File paths

### Format specifications:
```r
# CORRECT - use numbered placeholders for clarity
gettextf("Mean difference is %1$s with SE = %2$s", mean, se)

# AVOID - unnamed placeholders are harder for translators
gettextf("Mean difference is %s with SE = %s", mean, se)
```

### Special characters:
Write non-ASCII characters in R and QML as `\uXXXX`. In R, pass symbols as arguments instead of putting them into the translated string:
```r
label  <- gettextf("Hypothesized rate (%s)", "\u03BB\u2080")
symbol <- "\u03B2"                        # a symbol alone needs no translation
xName  <- bquote(paste(.(gettext("Population proportion")), ~theta))
```

### Percentage signs in format strings:
```r
# WRONG - single % will cause format error
label <- gettextf("%s% CI", 95)

# CORRECT - double %% in format string
label <- gettextf("%s%% CI", 95)
```

## 5) Translation Workflow

### Automated process:
1. Developers write code with `gettext()`/`gettextf()`/`qsTr()`
2. Translation extraction happens automatically
3. Weblate platform provides translation interface
4. Translators work on Weblate
5. Translation files synced back to repository automatically
6. `.github/workflows/translations.yml` handles automation

### Translation files:
```
po/                    # Sources of the R and QML translations (R-*.po, QML-*.po, *.pot)
inst/po/               # Compiled R translations
inst/qml/translations/ # Compiled QML translations
```

All of them are generated. Do not edit or regenerate them in a pull request that changes code.

## 6) Testing Translations

While we can't easily test all languages locally, ensure:
1. All user-visible strings are wrapped
2. Format strings use numbered placeholders
3. Percentage signs are doubled in format strings
4. No empty strings marked for translation
5. Context provided for ambiguous terms

## 7) Common Mistakes to Avoid

### ❌ WRONG:
```r
# Missing translation
tab <- createJaspTable(title = "Descriptive Statistics")

# Empty string marked for translation
label <- gettext("")

# Unnamed placeholders
msg <- gettextf("Found %s issues in %s", count, name)

# Single % for percentage
label <- gettextf("%s% Confidence Interval", 95)
```

### ✅ CORRECT:
```r
# Proper translation
tab <- createJaspTable(title = gettext("Descriptive Statistics"))

# No translation for empty string
label <- ""

# Numbered placeholders for translators
msg <- gettextf("Found %1$s issues in %2$s", count, name)

# Doubled %% for percentage
label <- gettextf("%s%% Confidence Interval", 95)
```

## 8) Translation Context

For ambiguous terms, use a longer string that is clear on its own: `gettext("Scale variable")` rather than `gettext("Scale")`.

## 9) Weblate Integration

- Weblate components: `<modulename>-qml` and `<modulename>-r`
- `.github/workflows/translations.yml` extracts and compiles the strings weekly, or when started by hand (`workflow_dispatch`)
- Weblate opens pull requests with new translations
