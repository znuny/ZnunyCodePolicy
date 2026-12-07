# --
# Copyright (C) 2001-2021 OTRS AG, https://otrs.com/
# Copyright (C) 2012-2022 Znuny GmbH, https://znuny.com/
# --
# This software comes with ABSOLUTELY NO WARRANTY. For details, see
# the enclosed file COPYING for license information (GPL). If you
# did not receive this file, see https://www.gnu.org/licenses/gpl-3.0.txt.
# --
package TidyAll::Plugin::Znuny::Base;

use strict;
use warnings;

use utf8;

use parent qw(Code::TidyAll::Plugin);

use Algorithm::Diff();
use Term::ANSIColor();
use Path::Tiny;

# Matches the line-level and block-level nofilter markers, e.g.
#     ## nofilter-line(TidyAll::Plugin::Znuny::Perl::Dumper)
#     // nofilter-start
#     /* nofilter-end(TidyAll::Plugin::Znuny::Perl::Dumper) */
#     <!-- nofilter-line -->
# Captures the marker type (line, start, end) and the optional list of plugin class names.
my $NoFilterMarkerRegex = qr{
    (?: \#+ | // | /\* | <!-- )
    \s*
    nofilter-(line|start|end) (?![\w-])
    (?: \s* \( ([^()]*) \) )?
}xms;

=head2 process_source_or_file()

    Ensures that the code and path of the currently checked file is accessible from all
    places. Is an overwritten function of Code::TidyAll::Plugin and will automatically be called.

    Also implements the line-level and block-level nofilter markers (see doc/en/nofilter.md):
    Lines that are marked with C<nofilter-line> or are enclosed by C<nofilter-start> and C<nofilter-end>
    (for the currently executed plugin) are replaced by empty lines before the plugin runs.
    The line numbers stay the same. Changes of a tidying plugin never touch the marked lines.

=cut

sub process_source_or_file { ## no critic
    my ( $Self, $OrigSource, $RelPath, $CheckOnly ) = @_;

    my $MaskedLineIndexes = $Self->_GetNoFilterMaskedLineIndexes( Code => $OrigSource );

    if ( !$MaskedLineIndexes ) {
        $Self->{CurrentlyCheckedCode}         = $OrigSource;
        $Self->{CurrentlyCheckedSOPMFilePath} = $RelPath;

        return $Self->SUPER::process_source_or_file( $OrigSource, $RelPath, $CheckOnly );
    }

    my @OrigLines   = split /\n/, $OrigSource, -1;
    my @MaskedLines = map { $MaskedLineIndexes->{$_} ? '' : $OrigLines[$_] } 0 .. $#OrigLines;
    my $MaskedSource = join "\n", @MaskedLines;

    $Self->{CurrentlyCheckedCode}         = $MaskedSource;
    $Self->{CurrentlyCheckedSOPMFilePath} = $RelPath;

    my ($NewMaskedSource) = $Self->SUPER::process_source_or_file( $MaskedSource, $RelPath, $CheckOnly );

    my $NewSource = $OrigSource;

    # Merge changes of the plugin back into the original source, but never touch the marked lines.
    if ( defined $NewMaskedSource && $NewMaskedSource ne $MaskedSource ) {
        my @NewMaskedLines = split /\n/, $NewMaskedSource, -1;

        my @NewLines;

        # Walk through the alignment of the masked source and the plugin result.
        $Self->_TraverseLineAlignment(
            OrigLines => \@MaskedLines,
            NewLines  => \@NewMaskedLines,
            OrigStart => 0,
            OrigEnd   => scalar @MaskedLines,
            NewStart  => 0,
            NewEnd    => scalar @NewMaskedLines,
            Callbacks => {

                # Unchanged line: take it from the plugin result, marked lines keep the original content.
                MATCH => sub {
                    my ( $OrigIndex, $NewIndex ) = @_;

                    push @NewLines,
                        $MaskedLineIndexes->{$OrigIndex}
                        ? $OrigLines[$OrigIndex]
                        : $NewMaskedLines[$NewIndex];
                },

                # Line was removed by the plugin, marked lines are never removed.
                DISCARD_A => sub {
                    my ($OrigIndex) = @_;

                    push @NewLines, $OrigLines[$OrigIndex] if $MaskedLineIndexes->{$OrigIndex};
                },

                # Line was added or changed by the plugin.
                DISCARD_B => sub {
                    my ($NewIndex) = @_;

                    push @NewLines, $NewMaskedLines[$NewIndex];
                },
            },
        );

        $NewSource = join "\n", @NewLines;
    }

    my $Diff;
    if ( $CheckOnly && $NewSource ne $OrigSource ) {
        $Diff = $Self->_maybe_diff( $OrigSource, $NewSource, $RelPath );
    }

    return ( $NewSource, $Diff );
}

=head2 GetCurrentlyCheckedCode()

    Returns the path to the currently checked file as given in the SOPM file list.

    my $FilePath = $TidyAllObject->GetCurrentlyCheckedCode();

    Returns e.g.: 'Kernel/System/CSV.pm'

=cut

sub GetCurrentlyCheckedCode {
    my ( $Self, $FilePath ) = @_;

    return $Self->{CurrentlyCheckedCode};
}

=head2 GetCurrentlyCheckedSOPMFilePath()

    Returns the path to the currently checked file as given in the SOPM file list.

    my $FilePath = $TidyAllObject->GetCurrentlyCheckedSOPMFilePath();

    Returns e.g.: 'Kernel/System/CSV.pm'

=cut

sub GetCurrentlyCheckedSOPMFilePath {
    my ( $Self, $FilePath ) = @_;

    return $Self->{CurrentlyCheckedSOPMFilePath};
}

=head2 GetTidyAllZnunyObject()

    Returns the TidyAll::Znuny object to access its functions.

    my $TidyAllZnunyObject = $TidyAllObject->GetTidyAllZnunyObject();

    Returns the TidyAll::Znuny object.

=cut

sub GetTidyAllZnunyObject {
    my ( $Self, %Param ) = @_;

    return $TidyAll::Znuny::Object;
}

=head2 GetSettings()

    Retrieves all settings stored in $TidyAll::Znuny::Settings.

    my $Settings = $TidyAllObject->GetSettings();

    Returns the stored values (can be empty hash).

=cut

sub GetSettings {
    my ( $Self, $Key ) = @_;

    my $TidyAllZnunyObject = $Self->GetTidyAllZnunyObject();
    return if !$TidyAllZnunyObject;

    return $TidyAllZnunyObject->GetSettings();
}

=head2 GetSetting()

    Retrieves the value of a single setting with the given key.

    my $Value = $TidyAllObject->GetSetting('Framework::Version');

    Returns the stored value or undef if the key does not exist.

=cut

sub GetSetting {
    my ( $Self, $Key ) = @_;

    my $TidyAllZnunyObject = $Self->GetTidyAllZnunyObject();
    return if !$TidyAllZnunyObject;

    return $TidyAllZnunyObject->GetSetting($Key);
}

=head2 IsPluginDisabled()

    Checks if the currently executed plugin is disabled for the file/code to be checked
    by checking for a 'nofilter' line.

    my $PluginIsDisabled = $TidyAllObject->IsPluginDisabled(
        Code => '...',

        # OR

        FilePath => 'Kernel/System/CSV.pm',
    );

=cut

sub IsPluginDisabled {
    my ( $Self, %Param ) = @_;

    my $PackageName = ref $Self;

    if ( !defined $Param{Code} && !defined $Param{FilePath} ) {
        $Self->AddErrorMessage(
            "Either parameter Code or FilePath is needed in call to IsPluginDisabled() in plugin $PackageName.\n"
        );
    }

    my $Code = defined $Param{Code} ? $Param{Code} : $Self->GetFileContent( $Param{FilePath} );

    return 1 if $Code =~ m{nofilter\([^()]*?\Q$PackageName\E}ism;

    return;
}

=head2 IsLineLevelNoFilterEnabled()

    Defines if the line-level and block-level nofilter markers (C<nofilter-line>, C<nofilter-start>
    and C<nofilter-end>) are applied for the plugin. Is enabled by default.
    Plugins that need to see the markers themselves can overwrite this function and return 0.

    my $IsEnabled = $TidyAllObject->IsLineLevelNoFilterEnabled();

=cut

sub IsLineLevelNoFilterEnabled {
    my ( $Self, %Param ) = @_;

    return 1;
}

=head2 GetNoFilterMarkers()

    Returns all line-level and block-level nofilter markers found in the given code, in the order
    of their appearance.

    my $Markers = $TidyAllObject->GetNoFilterMarkers(
        Code => '...',
    );

    Returns e.g.:

    [
        {
            Index   => 4,                  # zero-based line index
            Line    => 5,                  # line number
            Type    => 'line',             # line, start or end
            Classes => [                   # empty if the marker applies to all plugins
                'TidyAll::Plugin::Znuny::Perl::Dumper',
            ],
        },
    ]

    The result is cached for the last checked code, because all plugins of one file are called with the same code.

=cut

my $LastNoFilterCode;
my $LastNoFilterMarkers;

sub GetNoFilterMarkers {
    my ( $Self, %Param ) = @_;

    my $Code = $Param{Code};
    return [] if !defined $Code || !length $Code;

    # Fast path: most files do not use these markers.
    return [] if $Code !~ m{nofilter-(?:line|start|end)}ms;

    # Cache hit: same code as for the previous plugin.
    if ( defined $LastNoFilterCode && $LastNoFilterCode eq $Code ) {
        return $LastNoFilterMarkers;
    }

    my @Markers;
    my @Lines = split /\n/, $Code, -1;

    LINE:
    for my $Index ( 0 .. $#Lines ) {
        next LINE if index( $Lines[$Index], 'nofilter-' ) == -1;
        next LINE if $Lines[$Index] !~ $NoFilterMarkerRegex;

        my ( $Type, $ClassList ) = ( $1, $2 // '' );

        my @Classes = grep { length $_ } split /[\s,]+/, $ClassList;

        push @Markers, {
            Index   => $Index,
            Line    => $Index + 1,
            Type    => $Type,
            Classes => \@Classes,
        };
    }

    $LastNoFilterCode    = $Code;
    $LastNoFilterMarkers = \@Markers;

    return \@Markers;
}

=head2 IsParameterInFunctionCall()

Checks if a function call contains a specific parameter.
Works with single-line and multi-line function calls.

    my $HasParameter = $Self->IsParameterInFunctionCall(
        Code          => $Code,
        FunctionName  => 'DocumentComplete',
        ParameterName => 'UserType',
    );

=cut

sub IsParameterInFunctionCall {
    my ( $Self, %Param ) = @_;

    return 0 if !defined $Param{Code};
    return 0 if !defined $Param{FunctionName};
    return 0 if !defined $Param{ParameterName};

    my $FunctionName  = quotemeta $Param{FunctionName};
    my $ParameterName = quotemeta $Param{ParameterName};

    # Find all function calls and check if EVERY SINGLE ONE has the parameter
    my $Counter = 0;
    my $HasParameter = 0;

    LINE:
    for my $Line ( split /\n/, $Param{Code} ) {
        $Counter++;

        # Skip comment lines
        next LINE if $Line =~ m{^\s*\#}smx;

        # Skip if no function call on this line
        next LINE if $Line !~ m{\b$FunctionName\s*\(}m;

        $HasParameter = 1;

        # Extract this specific function call
        my $FunctionBlock = $Self->ExtractFunctionCall(
            Code         => $Param{Code},
            StartLine    => $Counter,
            FunctionName => $Param{FunctionName}
        );

        # If THIS function call doesn't have the parameter, return 0 immediately
        my $ParameterName = $Param{ParameterName};
        if ( $FunctionBlock !~ m{\Q$ParameterName\E\s*=>}m ) {
            return 0;
        }
    }

    # If we found function calls and ALL of them had the parameter, return 1
    # If we found no function calls at all, return 0
    return $HasParameter ? 1 : 0;
}

=head2 ExtractFunctionCall()

Extracts a complete function call including all parameters across multiple lines.
Returns the function call block as string.

    my $FunctionBlock = $Self->ExtractFunctionCall(
        Code         => $Code,
        StartLine    => $LineNumber,
        FunctionName => 'DocumentComplete',  # optional for validation
    );

=cut

sub ExtractFunctionCall {
    my ( $Self, %Param ) = @_;

    return '' if !defined $Param{Code};
    return '' if !defined $Param{StartLine};

    my @Lines = split /\n/, $Param{Code};
    my $FunctionBlock = '';
    my $OpenParens = 0;
    my $InFunction = 0;
    my $FunctionName = $Param{FunctionName} ? quotemeta $Param{FunctionName} : '\w+';

    for my $i ( $Param{StartLine} - 1 .. $#Lines ) {
        my $Line = $Lines[$i];

        # Start counting when we find the function call
        if ( !$InFunction && $Line =~ m{\b$FunctionName\s*\(} ) {
            $InFunction = 1;
        }

        next if !$InFunction;
        $FunctionBlock .= $Line . "\n";

        # Count opening and closing parentheses (ignore those in strings/comments)
        my $TempLine = $Line;
        $TempLine =~ s{#.*$}{};                    # Remove comments
        $TempLine =~ s{'[^']*'}{QUOTED}g;          # Remove single quotes
        $TempLine =~ s{"[^"]*"}{QUOTED}g;          # Remove double quotes

        $OpenParens += () = $TempLine =~ /\(/g;
        $OpenParens -= () = $TempLine =~ /\)/g;

        # Function call is complete when parentheses are balanced
        last if $OpenParens == 0;
    }

    return $FunctionBlock;
}

=head2 IsFrameworkVersionLessThan()

    Checks if the currently checked framework version is less than the given version.
    Only major and minor are compared; patch (third segment) is ignored.

    Returns true value if the currently checked framework version is less than the given version.

    my $IsFrameworkVersionLessThan = $TidyAllObject->IsFrameworkVersionLessThan('7.1');

=cut

sub IsFrameworkVersionLessThan {
    my ( $Self, $Version ) = @_;

    my $TidyAllZnunyObject = $Self->GetTidyAllZnunyObject();
    my $FrameworkVersion = $Self->GetSetting('Framework::Version');

    my %Version          = $TidyAllZnunyObject->GetSemanticVersion($Version);
    my %FrameworkVersion = $TidyAllZnunyObject->GetSemanticVersion($FrameworkVersion);

    if ($FrameworkVersion{Major}) {
        return 1 if $FrameworkVersion{Major} < $Version{Major};
        return 0 if $FrameworkVersion{Major} > $Version{Major};
        return 1 if $FrameworkVersion{Minor} < $Version{Minor};
        return 0;
    }

    # Default: if framework is unknown, return false (strict checks).
    return 0;
}

=head2 IsFrameworkVersionGreaterThan

    Checks if the currently checked framework version is greater than the given version.
    Only major and minor are compared; patch (third segment) is ignored.

    Returns true value if the currently checked framework version is greater than the given version.

    my $IsFrameworkVersionGreaterThan = $TidyAllObject->IsFrameworkVersionGreaterThan('7.1');

=cut

sub IsFrameworkVersionGreaterThan {
    my ( $Self, $Version ) = @_;

    my $TidyAllZnunyObject = $Self->GetTidyAllZnunyObject();
    my $FrameworkVersion = $Self->GetSetting('Framework::Version');

    my %Version          = $TidyAllZnunyObject->GetSemanticVersion($Version);
    my %FrameworkVersion = $TidyAllZnunyObject->GetSemanticVersion($FrameworkVersion);

    if ($FrameworkVersion{Major}) {
        return 1 if $FrameworkVersion{Major} > $Version{Major};
        return 0 if $FrameworkVersion{Major} < $Version{Major};
        return 1 if $FrameworkVersion{Minor} > $Version{Minor};
        return 0;
    }

    # Default: if framework is unknown, return false (strict checks).
    return 0;
}

=head2 AddErrorMessage()

    Adds an error message with the given priority for the currently checked file.

    $TidyAllObject->AddErrorMessage(
        'Your package <Description></Description> ends with at least two dots. Should be only one.',
    );

=cut

sub AddErrorMessage {
    my ( $Self, $ErrorMessage ) = @_;

    return $Self->AddMessage(
        Message  => $ErrorMessage,
        Priority => 'error',
    );
}

=head2 AddMessage()

    Adds a message with the given priority for the currently checked file.

    $TidyAllObject->AddMessage(
        Message  => 'Your package <Description></Description> ends with at least two dots. Should be only one.',
        Priority => 'error', # or: success, transform, warning, notice
    );

=cut

sub AddMessage {
    my ( $Self, %Param ) = @_;

    my $TidyAllZnunyObject = $Self->GetTidyAllZnunyObject();

    my %PriorityColorMap = (
        'success'   => 'green',
        'transform' => 'green',
        'warning'   => 'yellow',
        'notice'    => 'yellow',
        'error'     => 'red',
    );

    # Indent every line of message.
    my $Message = $Param{Message} // '';
    chomp $Message;

    my @MessageLines = split "\n", $Message;
    $Message = join "\n", map { "        $_" } @MessageLines;

    my $Priority = $Param{Priority} // 'warning';
    my $Color    = $PriorityColorMap{$Priority} // 'yellow';
    $Message     = $Self->ColorString( $Message // '', $Color );

    # Add plugin name to message.
    $Message = $Self->ColorString( ref $Self, 'cyan' ) . "\n$Message\n";

    my %MessageParam;
    if ( $Priority eq 'error' ) {
        $MessageParam{ErrorMessage} = $Message;
    }
    else {
        $MessageParam{Message} = $Message;
    }

    $TidyAllZnunyObject->AddFileCheckResult(
        FilePath => $Self->GetCurrentlyCheckedSOPMFilePath(),
        %MessageParam,
    );

    return;
}

=head2 ColorString()

    Colors the given string (see Term::ANSIColor::color()) if ANSI output is available and active
    and environment variable ZNUNY_CODE_POLICY_NO_COLOR_OUTPUT is not set.

    Otherwise the text stays unchanged.

    my $ColoredText = $TidyAllObject->ColorString( $String, 'green' );

=cut

sub ColorString {
    my ( $Self, $String, $Color ) = @_;

    return $String if $ENV{ZNUNY_CODE_POLICY_NO_COLOR_OUTPUT};

    return Term::ANSIColor::color($Color) . $String . Term::ANSIColor::color('reset');
}

=head2 GetFileContent()

    Returns content of the given file.

    my $Content = $TidyAllObject->GetFileContent(
        'Kernel/System/CSV.pm',
    );

=cut

sub GetFileContent {
    my ( $Self, $FilePath ) = @_;

    my $FileHandle;
    if ( !open $FileHandle, '<', $FilePath ) {    ## no critic
        $Self->AddErrorMessage("Can't open $FilePath");
    }

    my $Content = do { local $/ = undef; <$FileHandle> };
    close $FileHandle;

    return $Content;
}

=head2 IsOriginalOTRSCode()

    Checks if the given code has an OTRS AG copyright.

    my $IsOriginalOTRSCode = $TidyAllObject->IsOriginalOTRSCode($Code);

    Returns true value if given code is original OTRS code.

=cut

sub IsOriginalOTRSCode {
    my ( $Self, $Code ) = @_;

    return 1 if $Code =~ m{Copyright \(C\) 2001-20\d{2} OTRS AG}sm;

    return;
}

=head2 IsOriginalZnunyCode()

    Checks if the given code originally comes from Znuny.

    my $IsOriginalZnunyCode = $TidyAllObject->IsOriginalZnunyCode($Code);

    Returns true value if given code is original Znuny code.

=cut

sub IsOriginalZnunyCode {
    my ( $Self, $Code ) = @_;

    return if $Self->IsOriginalOTRSCode($Code);
    return if $Self->GetSetting('IsThirdPartyProduct');

    return 1 if $Code =~ m{Copyright .*? Znuny GmbH}sm;

    return;
}

=head2 GetZnunyVendorContext()

    Returns the vendor context for Znuny packages or framework.

    my $Context = $TidyAllObject->GetZnunyVendorContext();

=cut

sub GetZnunyVendorContext {
    my ($Self) = @_;

    my $IsFrameworkContext = $Self->GetSetting('Context::Framework');
    return 'org' if $IsFrameworkContext;

    my $Vendor = $Self->GetSetting('Vendor');
    return if ! defined $Vendor;
    return if $Vendor !~ m{\bZnuny\b}i;

    my $VendorURL = $Self->GetSetting('VendorURL');
    return if ! defined $VendorURL;
    return 'com' if $VendorURL =~ m{\bznuny\.com\b}i;
    return 'org' if $VendorURL =~ m{\bznuny\.org\b}i;

    return;
}

=head2 GetZnunyCopyrightString()

    Returns the current copyright string for Znuny (framework)
    or package files.

    my $CopyrightString = $TidyAllObject->GetZnunyCopyrightString($VendorContext);

=cut

sub GetZnunyCopyrightString {
    my ( $Self, $VendorContext ) = @_;

    return if !$VendorContext;

    my $CopyrightYear = $VendorContext eq 'org' ? 2021 : 2012;
    my $URL           = $VendorContext eq 'org' ? 'https://znuny.org/' : 'https://znuny.com/';

    my $CopyrightString = "Copyright (C) $CopyrightYear Znuny GmbH, $URL";

    return $CopyrightString;
}

=head2 _TraverseLineAlignment()

    Walks through the alignment of two versions of a file and calls the callbacks in the order of the lines:
    C<MATCH> (original and new index), C<DISCARD_A> (original index only) and C<DISCARD_B> (new index only).

    Plain Algorithm::Diff is very slow for files with many equal lines (like "}" or empty lines).
    Therefore the alignment is anchored on lines that are unique in both versions (patience diff).
    Only the small gaps between these anchors are compared with Algorithm::Diff.

    $Self->_TraverseLineAlignment(
        OrigLines => \@OrigLines,
        NewLines  => \@NewLines,
        OrigStart => 0,
        OrigEnd   => scalar @OrigLines,
        NewStart  => 0,
        NewEnd    => scalar @NewLines,
        Callbacks => { MATCH => sub {...}, DISCARD_A => sub {...}, DISCARD_B => sub {...} },
    );

=cut

sub _TraverseLineAlignment {
    my ( $Self, %Param ) = @_;

    my $OrigLines = $Param{OrigLines};
    my $NewLines  = $Param{NewLines};
    my $Callbacks = $Param{Callbacks};

    my ( $OrigStart, $OrigEnd ) = ( $Param{OrigStart}, $Param{OrigEnd} );
    my ( $NewStart,  $NewEnd )  = ( $Param{NewStart},  $Param{NewEnd} );

    # Common prefix.
    while ( $OrigStart < $OrigEnd && $NewStart < $NewEnd && $OrigLines->[$OrigStart] eq $NewLines->[$NewStart] ) {
        $Callbacks->{MATCH}->( $OrigStart, $NewStart );
        $OrigStart++;
        $NewStart++;
    }

    # Common suffix, emitted after the middle part.
    my $SuffixCount = 0;
    while (
        $OrigEnd > $OrigStart && $NewEnd > $NewStart && $OrigLines->[ $OrigEnd - 1 ] eq $NewLines->[ $NewEnd - 1 ]
        )
    {
        $OrigEnd--;
        $NewEnd--;
        $SuffixCount++;
    }

    if ( $OrigStart == $OrigEnd ) {
        $Callbacks->{DISCARD_B}->($_) for $NewStart .. $NewEnd - 1;
    }
    elsif ( $NewStart == $NewEnd ) {
        $Callbacks->{DISCARD_A}->($_) for $OrigStart .. $OrigEnd - 1;
    }
    else {
        my @Anchors = $Self->_FindUniqueLineAnchors(
            OrigLines => $OrigLines,
            NewLines  => $NewLines,
            OrigStart => $OrigStart,
            OrigEnd   => $OrigEnd,
            NewStart  => $NewStart,
            NewEnd    => $NewEnd,
        );

        if ( !@Anchors ) {

            # No unique lines in this part, compare it directly (only small parts are expected here).
            my @OrigPart = @{$OrigLines}[ $OrigStart .. $OrigEnd - 1 ];
            my @NewPart  = @{$NewLines}[ $NewStart .. $NewEnd - 1 ];

            # Hunk ranges are used instead of traverse_sequences(), its indexes for discarded lines are not reliable.
            my $Diff = Algorithm::Diff->new( \@OrigPart, \@NewPart );

            while ( $Diff->Next() ) {
                my ( $OrigMin, $OrigMax ) = ( $Diff->Min(1), $Diff->Max(1) );
                my ( $NewMin,  $NewMax )  = ( $Diff->Min(2), $Diff->Max(2) );

                if ( $Diff->Same() ) {
                    for my $Offset ( 0 .. $OrigMax - $OrigMin ) {
                        $Callbacks->{MATCH}->( $OrigStart + $OrigMin + $Offset, $NewStart + $NewMin + $Offset );
                    }

                    next;
                }

                $Callbacks->{DISCARD_A}->( $OrigStart + $_ ) for $OrigMin .. $OrigMax;
                $Callbacks->{DISCARD_B}->( $NewStart + $_ ) for $NewMin .. $NewMax;
            }
        }
        else {
            my ( $CurrentOrig, $CurrentNew ) = ( $OrigStart, $NewStart );

            for my $Anchor (@Anchors) {
                my ( $AnchorOrig, $AnchorNew ) = @{$Anchor};

                # Recursively align the part in front of the anchor.
                $Self->_TraverseLineAlignment(
                    %Param,
                    OrigStart => $CurrentOrig,
                    OrigEnd   => $AnchorOrig,
                    NewStart  => $CurrentNew,
                    NewEnd    => $AnchorNew,
                );

                $Callbacks->{MATCH}->( $AnchorOrig, $AnchorNew );

                $CurrentOrig = $AnchorOrig + 1;
                $CurrentNew  = $AnchorNew + 1;
            }

            # Part after the last anchor.
            $Self->_TraverseLineAlignment(
                %Param,
                OrigStart => $CurrentOrig,
                OrigEnd   => $OrigEnd,
                NewStart  => $CurrentNew,
                NewEnd    => $NewEnd,
            );
        }
    }

    # Emit the common suffix.
    for my $Offset ( 0 .. $SuffixCount - 1 ) {
        $Callbacks->{MATCH}->( $OrigEnd + $Offset, $NewEnd + $Offset );
    }

    return 1;
}

=head2 _FindUniqueLineAnchors()

    Returns the pairs [OrigIndex, NewIndex] of lines that occur exactly once in both parts and
    that keep their order (longest increasing subsequence). These pairs are used as anchors for the alignment.

    my @Anchors = $TidyAllObject->_FindUniqueLineAnchors(
        OrigLines => \@OrigLines,
        NewLines  => \@NewLines,
        OrigStart => 0,
        OrigEnd   => 10,
        NewStart  => 0,
        NewEnd    => 10,
    );

=cut

sub _FindUniqueLineAnchors {
    my ( $Self, %Param ) = @_;

    my $OrigLines = $Param{OrigLines};
    my $NewLines  = $Param{NewLines};

    my %OrigCount;
    $OrigCount{ $OrigLines->[$_] }++ for $Param{OrigStart} .. $Param{OrigEnd} - 1;

    my %NewCount;
    my %NewIndexOf;
    for my $Index ( $Param{NewStart} .. $Param{NewEnd} - 1 ) {
        $NewCount{ $NewLines->[$Index] }++;
        $NewIndexOf{ $NewLines->[$Index] } = $Index;
    }

    # Candidate pairs in the order of the original lines.
    my @Pairs;
    for my $OrigIndex ( $Param{OrigStart} .. $Param{OrigEnd} - 1 ) {
        my $Line = $OrigLines->[$OrigIndex];

        next if ( $OrigCount{$Line} // 0 ) != 1;
        next if ( $NewCount{$Line} // 0 ) != 1;

        push @Pairs, [ $OrigIndex, $NewIndexOf{$Line} ];
    }

    return if !@Pairs;

    # Longest increasing subsequence of the new indexes (patience sorting).
    my @Tails;
    my @Previous;

    for my $PairIndex ( 0 .. $#Pairs ) {
        my $Value = $Pairs[$PairIndex]->[1];

        my ( $Low, $High ) = ( 0, scalar @Tails );
        while ( $Low < $High ) {
            my $Middle = int( ( $Low + $High ) / 2 );

            if ( $Pairs[ $Tails[$Middle] ]->[1] < $Value ) {
                $Low = $Middle + 1;
            }
            else {
                $High = $Middle;
            }
        }

        $Previous[$PairIndex] = $Low > 0 ? $Tails[ $Low - 1 ] : undef;
        $Tails[$Low]          = $PairIndex;
    }

    my @Anchors;
    my $Current = @Tails ? $Tails[-1] : undef;

    while ( defined $Current ) {
        unshift @Anchors, $Pairs[$Current];
        $Current = $Previous[$Current];
    }

    return @Anchors;
}

=head2 _GetNoFilterMaskedLineIndexes()

    Determines the zero-based indexes of all lines that must be hidden from the currently executed plugin
    because of C<nofilter-line> markers or C<nofilter-start>/C<nofilter-end> blocks.

    Blocks are ignored if they are not valid for the plugin (nested C<nofilter-start>, C<nofilter-end> without
    C<nofilter-start> or C<nofilter-start> without C<nofilter-end>). This is reported by the plugin
    TidyAll::Plugin::Znuny::Common::NoFilter.

    my $MaskedLineIndexes = $TidyAllObject->_GetNoFilterMaskedLineIndexes(
        Code => '...',
    );

    Returns a hash reference (key is the line index) or undef if no line must be hidden.

=cut

sub _GetNoFilterMaskedLineIndexes {
    my ( $Self, %Param ) = @_;

    return if !$Self->IsLineLevelNoFilterEnabled();

    my $Markers = $Self->GetNoFilterMarkers( Code => $Param{Code} );
    return if !@{$Markers};

    my $PackageName = ref $Self;

    my %MaskedLineIndexes;
    my @BlockLineIndexes;
    my $BlockStartIndex;
    my $BlocksAreValid = 1;

    MARKER:
    for my $Marker ( @{$Markers} ) {

        # Marker is limited to other plugins.
        next MARKER if @{ $Marker->{Classes} } && !grep { $_ eq $PackageName } @{ $Marker->{Classes} };

        if ( $Marker->{Type} eq 'line' ) {
            $MaskedLineIndexes{ $Marker->{Index} } = 1;
            next MARKER;
        }

        if ( $Marker->{Type} eq 'start' ) {
            if ( defined $BlockStartIndex ) {
                $BlocksAreValid = 0;
                next MARKER;
            }

            $BlockStartIndex = $Marker->{Index};
            next MARKER;
        }

        # Type is end.
        if ( !defined $BlockStartIndex ) {
            $BlocksAreValid = 0;
            next MARKER;
        }

        push @BlockLineIndexes, $BlockStartIndex .. $Marker->{Index};
        undef $BlockStartIndex;
    }

    $BlocksAreValid = 0 if defined $BlockStartIndex;

    if ($BlocksAreValid) {
        $MaskedLineIndexes{$_} = 1 for @BlockLineIndexes;
    }

    return if !%MaskedLineIndexes;

    return \%MaskedLineIndexes;
}

1;
