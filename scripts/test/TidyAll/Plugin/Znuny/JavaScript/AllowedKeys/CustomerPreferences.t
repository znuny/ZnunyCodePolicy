# --
# Copyright (C) 2012 Znuny GmbH, https://znuny.com/
# --
# This software comes with ABSOLUTELY NO WARRANTY. For details, see
# the enclosed file COPYING for license information (AGPL). If you
# did not receive this file, see http://www.gnu.org/licenses/agpl.txt.
# --
## no critic (RequireExplicitPackage)
use strict;
use warnings;

use vars (qw($Self));
use utf8;

use scripts::test::TidyAll::Plugin::Znuny;

my @Tests = (
    {
        Name     => 'No PreferencesUpdate usage',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::CustomerPreferences)],
        Source   => <<'EOF',
Core.UI.Dialog.ShowAlert('Title', 'Body');
EOF
    },
    {
        Name     => 'Agent PreferencesUpdate is ignored by customer plugin',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::CustomerPreferences)],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('TotallyUnknownPreferenceKeyZZZ', Value);
EOF
    },
    {
        Name     => 'PreferencesUpdate in single-line comment is ignored',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::CustomerPreferences)],
        Source   => <<'EOF',
// Core.Customer.PreferencesUpdate('TotallyUnknownPreferenceKeyZZZ', Value);
EOF
    },
    {
        Name     => 'Known preference key matches AllowedKeys XML patterns (no messages)',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::CustomerPreferences)],
        Source   => <<'EOF',
Core.Customer.PreferencesUpdate('TicketProcessCategoryFavourites', Value);
EOF
    },
    {
        Name     => 'Unknown preference key reports error',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::CustomerPreferences)],
        Source   => <<'EOF',
Core.Customer.PreferencesUpdate('TotallyUnknownPreferenceKeyZZZ', Value);
EOF
        ExpectedMessageSubstring => [
            "Key 'TotallyUnknownPreferenceKeyZZZ'",
            'CustomerPreferences::AJAXUpdate::AllowedKeys###*',
        ],
    },
    {
        Name     => 'Notice when AllowedKeys XML cannot be loaded (wrong RootDir)',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::CustomerPreferences)],
        Settings => {
            'TidyAll::RootDir'     => '/tmp',
            'FilePaths::Directory' => ['Kernel/Config/Files/ZZZ.xml'],
        },
        Source => <<'EOF',
Core.Customer.PreferencesUpdate('AnotherKey', Value);
EOF
        ExpectedMessageSubstring => [
            'Could not load CustomerPreferences::AJAXUpdate::AllowedKeys',
            'Core.Customer.PreferencesUpdate',
        ],
    },
);

$Self->scripts::test::TidyAll::Plugin::Znuny::Run( Tests => \@Tests );

1;
