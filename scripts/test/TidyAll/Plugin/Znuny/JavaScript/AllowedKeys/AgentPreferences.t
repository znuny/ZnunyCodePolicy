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
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)],
        Source   => <<'EOF',
Core.UI.Dialog.ShowAlert('Title', 'Body');
EOF
    },
    {
        Name     => 'PreferencesUpdate in single-line comment is ignored',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)],
        Source   => <<'EOF',
// Core.Agent.PreferencesUpdate('UserSystemConfigurationCategory', SelectedCategory);
EOF
    },
    {
        Name     => 'PreferencesUpdate in block-comment-start line is ignored',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)],
        Source   => <<'EOF',
/* Core.Agent.PreferencesUpdate('UserSystemConfigurationCategory', SelectedCategory); */
EOF
    },
    {
        Name     => 'Known preference key matches AllowedKeys XML patterns (no messages)',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('UserSystemConfigurationCategory', SelectedCategory);
EOF
    },
    {
        Name     => 'Unknown preference key reports error',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)],
        Source   => <<'EOF',
Core.Agent.PreferencesUpdate('TotallyUnknownPreferenceKeyZZZ', SomeValue);
EOF
        ExpectedMessageSubstring => [
            "Key 'TotallyUnknownPreferenceKeyZZZ'",
            'AgentPreferences::AJAXUpdate::AllowedKeys###*',
        ],
    },
    {
        Name     => 'Multiple unknown keys report multiple errors',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)],
        Source   => <<'EOF',
if (Condition) {
    Core.Agent.PreferencesUpdate('UnknownKeyA', ValueA);
}
Core.Agent.PreferencesUpdate('UnknownKeyB', ValueB);
EOF
        ExpectedMessageSubstring => [
            "Key 'UnknownKeyA'",
            "Key 'UnknownKeyB'",
        ],
    },
    {
        Name     => 'Notice when AllowedKeys XML cannot be loaded (wrong RootDir)',
        Filename => 'Test.js',
        Plugins  => [qw(TidyAll::Plugin::Znuny::JavaScript::AllowedKeys::AgentPreferences)],
        Settings => {
            'TidyAll::RootDir'     => '/tmp',
            'FilePaths::Directory' => ['Kernel/Config/Files/ZZZ.xml'],
        },
        Source => <<'EOF',
Core.Agent.PreferencesUpdate('AnotherKey', AnotherValue);
EOF
        ExpectedMessageSubstring => [
            'Could not load AgentPreferences::AJAXUpdate::AllowedKeys',
            'Core.Agent.PreferencesUpdate',
        ],
    },
);

$Self->scripts::test::TidyAll::Plugin::Znuny::Run( Tests => \@Tests );

1;
