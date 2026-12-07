# --
# Copyright (C) 2012 Znuny GmbH, https://znuny.com/
# --
# This software comes with ABSOLUTELY NO WARRANTY. For details, see
# the enclosed file COPYING for license information (AGPL). If you
# did not receive this file, see http://www.gnu.org/licenses/agpl.txt.
# --

## nofilter(TidyAll::Plugin::Znuny::Common::NoFilter)
## nofilter(TidyAll::Plugin::Znuny::Common::NoFilterMarkers)
## nofilter(TidyAll::Plugin::Znuny::Deprecated::OTRSInfoGet)
## no critic (RequireExplicitPackage)

use strict;
use warnings;

use vars (qw($Self));
use utf8;

use scripts::test::TidyAll::Plugin::Znuny;

# Make the test plugin known to the module loader (file scope, so it stays for the whole run).
local $INC{'TidyAll/Plugin/Znuny/Test/LineCountChanger.pm'} = 1;

# Test plugin that changes the number of lines:
# Duplicates lines starting with 'DUPLICATE ME' and removes lines starting with 'DELETE ME'.
{

    package TidyAll::Plugin::Znuny::Test::LineCountChanger;    ## no critic

    use parent qw(TidyAll::Plugin::Znuny::Base);

    sub transform_source {                                     ## no critic
        my ( $Self, $Code ) = @_;

        my @NewLines;
        LINE:
        for my $Line ( split /\n/, $Code, -1 ) {
            next LINE if $Line =~ m{\ADELETE ME};

            push @NewLines, $Line;
            push @NewLines, $Line if $Line =~ m{\ADUPLICATE ME};
        }

        return join "\n", @NewLines;
    }

    1;
}

my $AgentPreferencesPlugin = 'TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences';
my $AgentSessionPlugin     = 'TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentSession';
my $OTRSInfoGetPlugin      = 'TidyAll::Plugin::Znuny::Deprecated::OTRSInfoGet';
my $LineCountChangerPlugin = 'TidyAll::Plugin::Znuny::Test::LineCountChanger';

my @Tests = (

    #
    # nofilter-line, validating plugin
    #
    {
        Name     => 'Without marker the unknown key is reported (control test)',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value);
EOF
        ExpectedMessageSubstring => "Line 1: Key 'UnknownKeyA' is not matched",
    },
    {
        Name     => 'nofilter-line without plugin disables all plugins for the line',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value); // nofilter-line
EOF
    },
    {
        Name     => 'nofilter-line with empty plugin list disables all plugins for the line',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value); // nofilter-line()
EOF
    },
    {
        Name     => 'nofilter-line with plugin disables this plugin for the line',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value); // nofilter-line(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)
EOF
    },
    {
        Name     => 'nofilter-line with several plugins disables the plugin for the line',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value); // nofilter-line(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentSession, TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)
EOF
    },
    {
        Name     => 'nofilter-line for another plugin does not disable this plugin',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value); // nofilter-line(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentSession)
EOF
        ExpectedMessageSubstring => "Line 1: Key 'UnknownKeyA' is not matched",
    },
    {
        Name     => 'nofilter-line must not match plugin names that only start with the given name',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value); // nofilter-line(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferencesOther)
EOF
        ExpectedMessageSubstring => "Line 1: Key 'UnknownKeyA' is not matched",
    },
    {
        Name     => 'nofilter-line only disables the plugin for its own line',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value);
Core.Agent.PreferencesUpdate('UnknownKeyB', Value); // nofilter-line
Core.Agent.PreferencesUpdate('UnknownKeyC', Value);
EOF
        ExpectedMessageSubstring => [
            "Line 1: Key 'UnknownKeyA' is not matched",
            "Line 3: Key 'UnknownKeyC' is not matched",
        ],
    },
    {
        Name     => 'nofilter-line works with block comment syntax',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value); /* nofilter-line */
EOF
    },
    {
        Name     => 'nofilter-line works with hash comment syntax',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value); ## nofilter-line
EOF
    },
    {
        Name     => 'nofilter-line works with xml comment syntax',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value); <!-- nofilter-line -->
EOF
    },
    {
        Name     => 'nofilter-line on the first line of a multi-line call disables the call',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', // nofilter-line
    Value
);
EOF
    },
    {
        Name     => 'Text without comment sign is not a nofilter-line marker',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value); nofilter-line
EOF
        ExpectedMessageSubstring => "Line 1: Key 'UnknownKeyA' is not matched",
    },

    #
    # nofilter-start / nofilter-end, validating plugin
    #
    {
        Name     => 'nofilter-start and nofilter-end disable all plugins in between',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
// nofilter-start
Core.Agent.PreferencesUpdate('UnknownKeyA', Value);
Core.Agent.PreferencesUpdate('UnknownKeyB', Value);
// nofilter-end
EOF
    },
    {
        Name     => 'nofilter-start and nofilter-end with plugin disable this plugin in between',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
// nofilter-start(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)
Core.Agent.PreferencesUpdate('UnknownKeyA', Value);
Core.Agent.PreferencesUpdate('UnknownKeyB', Value);
// nofilter-end(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)
EOF
    },
    {
        Name     => 'nofilter-start and nofilter-end for another plugin do not disable this plugin',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
// nofilter-start(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentSession)
Core.Agent.PreferencesUpdate('UnknownKeyA', Value);
// nofilter-end(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentSession)
EOF
        ExpectedMessageSubstring => "Line 2: Key 'UnknownKeyA' is not matched",
    },
    {
        Name     => 'nofilter-start and nofilter-end only disable the plugin between the markers',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value);
/* nofilter-start */
Core.Agent.PreferencesUpdate('UnknownKeyB', Value);
/* nofilter-end */
Core.Agent.PreferencesUpdate('UnknownKeyC', Value);
EOF
        ExpectedMessageSubstring => [
            "Line 1: Key 'UnknownKeyA' is not matched",
            "Line 5: Key 'UnknownKeyC' is not matched",
        ],
    },
    {
        Name     => 'Several blocks can be used in one file',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
// nofilter-start
Core.Agent.PreferencesUpdate('UnknownKeyA', Value);
// nofilter-end
Core.Agent.PreferencesUpdate('UnknownKeyB', Value);
// nofilter-start
Core.Agent.PreferencesUpdate('UnknownKeyC', Value);
// nofilter-end
EOF
        ExpectedMessageSubstring => "Line 4: Key 'UnknownKeyB' is not matched",
    },
    {
        Name     => 'Block without nofilter-end is ignored (reported by NoFilter plugin)',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
// nofilter-start
Core.Agent.PreferencesUpdate('UnknownKeyA', Value);
EOF
        ExpectedMessageSubstring => "Line 2: Key 'UnknownKeyA' is not matched",
    },
    {
        Name     => 'Block without nofilter-start is ignored (reported by NoFilter plugin)',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value);
// nofilter-end
EOF
        ExpectedMessageSubstring => "Line 1: Key 'UnknownKeyA' is not matched",
    },
    {
        Name     => 'Nested blocks are ignored (reported by NoFilter plugin)',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
// nofilter-start
// nofilter-start
Core.Agent.PreferencesUpdate('UnknownKeyA', Value);
// nofilter-end
// nofilter-end
EOF
        ExpectedMessageSubstring => "Line 3: Key 'UnknownKeyA' is not matched",
    },
    {
        Name     => 'nofilter-line works inside of a block for another plugin',
        Filename => 'Test.js',
        Plugins  => [$AgentPreferencesPlugin],
        Source   => <<'EOF',
// nofilter-start(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentSession)
Core.Agent.PreferencesUpdate('UnknownKeyA', Value);
Core.Agent.PreferencesUpdate('UnknownKeyB', Value); // nofilter-line
// nofilter-end(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentSession)
EOF
        ExpectedMessageSubstring => "Line 2: Key 'UnknownKeyA' is not matched",
    },
    {
        Name     => 'Other plugin is not affected by nofilter-line for this plugin',
        Filename => 'Test.js',
        Plugins  => [$AgentSessionPlugin],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UnknownKeyA', Value); // nofilter-line(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)
Core.Agent.UpdateSessionID('UnknownKeyB', Value);
EOF
        ExpectedMessageSubstring => "Line 2: Key 'UnknownKeyB' is not matched",
    },

    #
    # Tidying plugins: marked lines must never be changed.
    #
    {
        Name     => 'Tidying plugin changes lines without marker (control test)',
        Filename => 'Kernel/System/User.pm',
        Plugins  => [$OTRSInfoGetPlugin],
        Settings => {
            'Framework::Version' => '7.4.1',
        },
        Source => <<'EOF',
$EnvObject->ZnunyInfoGet();
$EnvObject->OTRSInfoGet();
EOF
        ExpectedSource => <<'EOF',
$EnvObject->ZnunyInfoGet();
$EnvObject->ZnunyInfoGet();
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'Tidying plugin does not change lines marked with nofilter-line',
        Filename => 'Kernel/System/User.pm',
        Plugins  => [$OTRSInfoGetPlugin],
        Settings => {
            'Framework::Version' => '7.4.1',
        },
        Source => <<'EOF',
$EnvObject->ZnunyInfoGet();
$EnvObject->OTRSInfoGet();    ## nofilter-line(TidyAll::Plugin::Znuny::Deprecated::OTRSInfoGet)
$EnvObject->OTRSInfoGet();
EOF
        ExpectedSource => <<'EOF',
$EnvObject->ZnunyInfoGet();
$EnvObject->OTRSInfoGet();    ## nofilter-line(TidyAll::Plugin::Znuny::Deprecated::OTRSInfoGet)
$EnvObject->ZnunyInfoGet();
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'Tidying plugin does not change lines of a nofilter block',
        Filename => 'Kernel/System/User.pm',
        Plugins  => [$OTRSInfoGetPlugin],
        Settings => {
            'Framework::Version' => '7.4.1',
        },
        Source => <<'EOF',
$EnvObject->OTRSInfoGet();
## nofilter-start
$EnvObject->OTRSInfoGet();
$EnvObject->OTRSInfoGet();
## nofilter-end
$EnvObject->OTRSInfoGet();
EOF
        ExpectedSource => <<'EOF',
$EnvObject->ZnunyInfoGet();
## nofilter-start
$EnvObject->OTRSInfoGet();
$EnvObject->OTRSInfoGet();
## nofilter-end
$EnvObject->ZnunyInfoGet();
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'Tidying plugin changes lines if nofilter-line is for another plugin',
        Filename => 'Kernel/System/User.pm',
        Plugins  => [$OTRSInfoGetPlugin],
        Settings => {
            'Framework::Version' => '7.4.1',
        },
        Source => <<'EOF',
$EnvObject->OTRSInfoGet();    ## nofilter-line(TidyAll::Plugin::Znuny::Perl::Dumper)
EOF
        ExpectedSource => <<'EOF',
$EnvObject->ZnunyInfoGet();    ## nofilter-line(TidyAll::Plugin::Znuny::Perl::Dumper)
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'Tidying plugin that adds and removes lines keeps lines marked with nofilter-line',
        Filename => 'Test.txt',
        Plugins  => [$LineCountChangerPlugin],
        Source   => <<'EOF',
DUPLICATE ME
DELETE ME
keep
DUPLICATE ME ## nofilter-line
DELETE ME ## nofilter-line
last
EOF
        ExpectedSource => <<'EOF',
DUPLICATE ME
DUPLICATE ME
keep
DUPLICATE ME ## nofilter-line
DELETE ME ## nofilter-line
last
EOF
        ExpectedMessageSubstring => undef,
    },
    {
        Name     => 'Tidying plugin that adds and removes lines keeps lines of a nofilter block',
        Filename => 'Test.txt',
        Plugins  => [$LineCountChangerPlugin],
        Source   => <<'EOF',
DELETE ME
## nofilter-start
DELETE ME
DUPLICATE ME
## nofilter-end
DUPLICATE ME
EOF
        ExpectedSource => <<'EOF',
## nofilter-start
DELETE ME
DUPLICATE ME
## nofilter-end
DUPLICATE ME
DUPLICATE ME
EOF
        ExpectedMessageSubstring => undef,
    },
);

$Self->scripts::test::TidyAll::Plugin::Znuny::Run( Tests => \@Tests );

1;
