# --
# Copyright (C) 2012-2025 Znuny GmbH, https://znuny.com/
# --
# This software comes with ABSOLUTELY NO WARRANTY. For details, see
# the enclosed file COPYING for license information (GPL). If you
# did not receive this file, see https://www.gnu.org/licenses/gpl-3.0.txt.
# --

package TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::Base;

use strict;
use warnings;

use parent qw(TidyAll::Plugin::Znuny::Base);

use Path::Tiny qw(path);

our %_AllowedKeyRegexCache;

=head1 SYNOPSIS

Base class for plugins that ensure that JavaScript code updating preferences/session data via AJAX
uses keys that match at least one C<< <Item> >> regular expression of the corresponding
C<*::AJAXUpdate::AllowedKeys###*> SysConfig settings from F<Kernel/Config/Files/XML/*.xml>.

Subclasses must implement:

=over 4

=item C<GetFunctionName()>

JavaScript function name, e.g. C<Core.Agent.PreferencesUpdate>.

=item C<GetSettingName()>

SysConfig setting name without sub key, e.g. C<AgentPreferences::AJAXUpdate::AllowedKeys>.

=back

=cut

sub GetFunctionName {
    die 'GetFunctionName() must be implemented by subclass.'
}    ## no critic

sub GetSettingName  {
    die 'GetSettingName() must be implemented by subclass.'
}     ## no critic

sub validate_source {    ## no critic
    my ( $Self, $Code ) = @_;

    return if $Self->IsPluginDisabled( Code => $Code );

    my $FunctionName      = $Self->GetFunctionName();
    my $FunctionNameRegex = quotemeta $FunctionName;
    my $SettingName       = $Self->GetSettingName();
    my $SettingNameStar   = "$SettingName###*";

    my @RegexObjects = $Self->_LoadAllowedKeyRegexObjects();
    my $HavePatterns = @RegexObjects;

    my @ErrorMessages;
    my @NoticeMessages;

    my $LineCounter = 0;

    LINE:
    for my $Line ( split( /\n/, $Code ) ) {
        $LineCounter++;

        # Ignore single line comments.
        next LINE if $Line =~ m{\A\s*//};
        next LINE if $Line =~ m{\A\s*/\*};

        next LINE if $Line !~ m{$FunctionNameRegex};

        my $CallBlock = $Self->ExtractFunctionCall(
            Code         => $Code,
            StartLine    => $LineCounter,
            FunctionName => $FunctionName,
        );

        if ( !$CallBlock ) {
            push @ErrorMessages, "Line $LineCounter: Could not parse $FunctionName(...) call.";
            next LINE;
        }

        my ( $Key, $KeyKind ) = $Self->_ExtractFirstKey($CallBlock);

        if ( !defined $KeyKind ) {
            push @ErrorMessages, "Line $LineCounter: Could not determine key (first argument) of $FunctionName.";
            next LINE;
        }

        if ( $KeyKind eq 'dynamic' ) {
            if ($HavePatterns) {
                push @NoticeMessages,
                    "Line $LineCounter: Variable key as first argument to $FunctionName; confirm the key is allowed in $SettingNameStar SysConfig (Kernel/Config/Files/XML).";
            }
            else {
                push @NoticeMessages, "Line $LineCounter: $Line";
            }
            next LINE;
        }

        if ($HavePatterns) {
            my $Matched;
            REGEX:
            for my $QR (@RegexObjects) {
                if ( $Key =~ $QR ) {
                    $Matched = 1;
                    last REGEX;
                }
            }
            if ( !$Matched ) {
                push @ErrorMessages,
                    "Line $LineCounter: Key '$Key' is not matched by any $SettingNameStar <Item> regex in Kernel/Config/Files/XML.";
            }
        }
        else {
            push @NoticeMessages, "Line $LineCounter: $Line";
        }
    }

    if ( !$HavePatterns && @NoticeMessages ) {
        my $Message
            = "Found $FunctionName call(s). Could not load $SettingName <Item> patterns from Kernel/Config/Files/XML (check TidyAll::RootDir). Please verify matching SysConfig $SettingName###<Context> settings manually.\n";
        $Message .= "\nAffected lines:";
        for my $Finding (@NoticeMessages) {
            $Message .= "\n    $Finding";
        }
        $Self->AddMessage(
            Message  => $Message,
            Priority => 'notice',
        );
    }
    elsif ($HavePatterns) {
        for my $Msg (@NoticeMessages) {
            $Self->AddMessage(
                Message  => $Msg,
                Priority => 'notice',
            );
        }
    }

    for my $Msg (@ErrorMessages) {
        # TODO: Denny, change to error message, after all checks are done
        # $Self->AddErrorMessage($Msg);
        $Self->AddMessage(
            Message  => $Msg,
            Priority => 'notice',
        );
}

    return;
}

=head2 _ExtractFirstKey()

    Extracts the first argument (the preference or session key) of the function call in the given call block.

    Returns the key and its kind:

        ( $Key, 'literal' )   # key is a quoted string literal, e.g. 'UserClosedNotifications'
        ( $Arg, 'dynamic' )   # key is a non-literal expression, e.g. a variable
        ()                    # no usable first argument found

    my ( $Key, $KeyKind ) = $Self->_ExtractFirstKey($CallBlock);

=cut

sub _ExtractFirstKey {
    my ( $Self, $CallBlock ) = @_;

    my $FunctionNameRegex = quotemeta $Self->GetFunctionName();

    if ( $CallBlock =~ /$FunctionNameRegex\s*\(\s*['"]([^'"]+)['"]/s ) {
        return ( $1, 'literal' );
    }

    if ( $CallBlock =~ /$FunctionNameRegex\s*\(\s*([^,)]+?)\s*[,)]/s ) {
        my $Arg = $1;
        $Arg =~ s{\A\s+|\s+\z}{}g;
        if ( length $Arg ) {
            return ( $Arg, 'dynamic' );
        }
    }

    return;
}

=head2 _LoadAllowedKeyRegexObjects()

    Loads all C<< <Item> >> regular expressions of the settings C<< $SettingName###<Context> >> from
    F<Kernel/Config/Files/XML/*.xml> (below C<TidyAll::RootDir>) and returns them as compiled regex objects.

    Returns an empty list if the XML directory does not exist or no patterns could be loaded.
    Results are cached per XML directory and setting name. Patterns that fail to compile are skipped.

    my @RegexObjects = $Self->_LoadAllowedKeyRegexObjects();

=cut

sub _LoadAllowedKeyRegexObjects {
    my ($Self) = @_;

    my $RootDir = $Self->GetSetting('TidyAll::RootDir') // '';
    my $XmlDir  = "$RootDir/Kernel/Config/Files/XML";

    return () if !$RootDir || !-d $XmlDir;

    my $SettingName = $Self->GetSettingName();
    my $CacheKey    = "$XmlDir|$SettingName";

    if ( exists $_AllowedKeyRegexCache{$CacheKey} ) {
        return @{ $_AllowedKeyRegexCache{$CacheKey} };
    }

    my $SettingNameRegex = quotemeta $SettingName;

    my @Compiled;

    FILE:
    for my $File ( sort glob "$XmlDir/*.xml" ) {
        my $Content = eval { path($File)->slurp_utf8 };
        next FILE if !defined $Content;

        $Content =~ s{<!--.*?-->}{}gsm;

        while (
            $Content =~ m{
                <Setting\s+[^>]*\bName="${SettingNameRegex}\#\#\#[^"]+"[^>]*>
                (.*?)
                </Setting>
            }sgx
            )
        {
            my $SettingBlock = $1;

            while ( $SettingBlock =~ m{<Item>(.*?)</Item>}sg ) {
                my $Pattern = $1;
                $Pattern =~ s{\A\s+|\s+\z}{}g;
                next if !length $Pattern;

                my $QR;
                if ( !eval { $QR = qr/$Pattern/; 1 } ) {
                    next;
                }
                push @Compiled, $QR;
            }
        }
    }

    $_AllowedKeyRegexCache{$CacheKey} = \@Compiled;

    return @Compiled;
}

1;
