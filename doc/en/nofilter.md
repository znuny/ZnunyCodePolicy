# Disabling plugins with `nofilter`

Sometimes a plugin reports something that is intentional and cannot or should not be changed.
For these cases plugins can be disabled with `nofilter` comments, either for a whole file, for a single line or for a block of lines.

`nofilter` is a convention of the OTRS/Znuny code policy. It is **not** a feature of `Code::TidyAll`.
It is implemented in `TidyAll::Plugin::Znuny::Base` and normalized/validated by the plugin `TidyAll::Plugin::Znuny::Common::NoFilter`.

| Marker                                      | Disables                                  |
|---------------------------------------------|-------------------------------------------|
| `nofilter(<plugin class>)`                  | the plugin for the whole file             |
| `nofilter-line` / `nofilter-line(<plugin class>)`   | all plugins / the plugin for one line     |
| `nofilter-start` + `nofilter-end` (optionally with `(<plugin class>)`) | all plugins / the plugin for a block of lines |

## Plugin class name

`<plugin class>` is the full class name of the plugin, for example `TidyAll::Plugin::Znuny::Perl::PerlCritic`.
The class name is shown in the output of the code policy, for example:

```
[Warning] TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences
```

## Comment syntax

All markers have to be written in the comment syntax of the file type:

| File type                              | Syntax                                      |
|----------------------------------------|---------------------------------------------|
| Perl and other files with `#` comments | `## nofilter(...)` (`# nofilter(...)` is also accepted) |
| JavaScript                             | `// nofilter(...)`                          |
| CSS and other block comments           | `/* nofilter(...) */`                       |
| XML                                    | `<!-- nofilter(...) -->`                    |

The same comment signs are used for `nofilter-line`, `nofilter-start` and `nofilter-end`.

## Whole file: `nofilter(<plugin class>)`

```
nofilter(<plugin class>)
```

Disables the **named plugin** for the **whole file**. All other plugins keep checking the file.
Use one `nofilter(...)` line per plugin.

Example (JavaScript):

```js
// nofilter(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)
```

Example (Perl), taken from `bin/znuny.CodePolicy.pl`:

```perl
## nofilter(TidyAll::Plugin::Znuny::Perl::PerlCritic)
```

The marker is found by searching the complete file content, so the position in the file does not matter.
By convention put it near the top of the file, below the license header.

## Single line: `nofilter-line`

```
nofilter-line
nofilter-line(<plugin class>)
nofilter-line(<plugin class>, <plugin class>)
```

Write the marker in a comment in the line that should be ignored.

* `nofilter-line` without a plugin class: **all** plugins ignore the line.
* `nofilter-line(<plugin class>)`: only the named plugin(s) ignore the line. Separate several classes with commas or spaces.
  All other plugins keep checking the line.

Examples:

```js
Core.Agent.PreferencesUpdate(WidgetID, Value); // nofilter-line(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)

Core.Agent.PreferencesUpdate(WidgetID, Value); // nofilter-line
```

```perl
my $Dump = Data::Dumper::Dumper($Data);    ## nofilter-line(TidyAll::Plugin::Znuny::Perl::Dumper)
```

For calls that span several lines put the marker in the **first** line of the call:

```js
Core.Agent.PreferencesUpdate(WidgetID, // nofilter-line(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)
    Value
);
```

## Block: `nofilter-start` and `nofilter-end`

```
nofilter-start
...
nofilter-end

nofilter-start(<plugin class>)
...
nofilter-end(<plugin class>)
```

All lines from the line with `nofilter-start` up to and including the line with `nofilter-end` are ignored.

* Without plugin class: **all** plugins ignore the block.
* With plugin class: only the named plugin(s) ignore the block. Start and end must name the same plugin class(es).

Example:

```js
// nofilter-start(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)
Core.Agent.PreferencesUpdate(WidgetID1, Value);
Core.Agent.PreferencesUpdate(WidgetID2, Value);
// nofilter-end(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)
```

Rules:

* A block must not be nested in another block of the same plugin class list.
* Every `nofilter-start` needs a `nofilter-end` and vice versa.
* Several blocks can be used in one file.
* Invalid blocks (missing start or end, nesting) are **ignored**, i.e. the lines are checked normally.
  The plugin `TidyAll::Plugin::Znuny::Common::NoFilter` reports them as errors, for example
  `Line 2: Found nofilter-start without matching nofilter-end.`
* `nofilter-line` can be used inside and outside of blocks.

## How it works

For `nofilter-line` and `nofilter-start`/`nofilter-end` the code policy replaces the marked lines with
empty lines before a plugin runs (`process_source_or_file()` in `TidyAll::Plugin::Znuny::Base`).
This has the following consequences:

* The plugin does not see the marked lines at all. All Znuny plugins are supported, because they all inherit from `TidyAll::Plugin::Znuny::Base`.
* Line numbers in messages stay correct, because only the content is removed.
* The marked lines are also **never changed** by tidying plugins. Changes of a plugin for the other lines are applied as usual, even if the plugin adds or removes lines.
* The marker lines themselves are part of the ignored lines.
* The plugin `TidyAll::Plugin::Znuny::Common::NoFilter` is an exception. It sees the complete file to be able to validate the markers.

The markers are found by searching the complete file content, so a marker also counts when it appears inside a
string or a heredoc.

## Automatic normalization of `nofilter(...)`

The plugin `TidyAll::Plugin::Znuny::Common::NoFilter` rewrites `nofilter(...)` lines to the canonical form
when the code policy tidies a file:

* `# nofilter(...)`, `#nofilter(...)`, `## no filter (...)` and similar variants become `## nofilter(...)`
  in Perl-like files. Equivalent rewrites apply to `// nofilter(...)` (JavaScript),
  `/* nofilter(...) */` (CSS) and `<!-- nofilter(...) -->` (XML).
* Text after the closing bracket on the same line is removed.
* `OTRS` plugin names are renamed to the matching `Znuny` plugin names
  (for example `TidyAll::Plugin::OTRS::Perl::PerlCritic` becomes `TidyAll::Plugin::Znuny::Perl::PerlCritic`).
* `nofilter(...)` lines for `OTRS` plugins that do not exist (anymore) are removed.

If a `nofilter(...)` marker is found but is not in a valid form, the plugin reports
`Found invalid nofilter() line!` (XML: `Found invalid nofilter() XML line!`).

`nofilter-line`, `nofilter-start` and `nofilter-end` are not rewritten.

## Writing plugins

Plugins that extend `TidyAll::Plugin::Znuny::Base` should honor the file-wide marker at the start of
`validate_source()`, `transform_source()` and similar methods:

```perl
return if $Self->IsPluginDisabled( Code => $Code );
```

`IsPluginDisabled()` accepts either `Code` (file content) or `FilePath`.

`nofilter-line`, `nofilter-start` and `nofilter-end` are handled automatically for every plugin,
no code is needed in the plugin. A plugin that needs to see the markers itself can overwrite
`IsLineLevelNoFilterEnabled()` and return `0`.

## Tests

* `scripts/test/TidyAll/Plugin/Znuny/Common/NoFilter.t`: normalization of `nofilter(...)` and validation of the block markers.
* `scripts/test/TidyAll/Plugin/Znuny/Common/NoFilterMarkers.t`: behavior of `nofilter-line`, `nofilter-start` and `nofilter-end`
  for validating and tidying plugins.
* Plugin tests under `scripts/test/TidyAll/Plugin/Znuny/XML/Database/` for tests
  that check that `nofilter` disables a plugin.
